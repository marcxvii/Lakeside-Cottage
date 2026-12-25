#include "Core/LakesideSaveGameSubsystem.h"
#include "Components/PointLightComponent.h"
#include "Components/RectLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "EngineUtils.h"
#include "Engine/PointLight.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/World.h"
#include "HAL/FileManagerGeneric.h"
#include "Kismet/GameplayStatics.h"
#include "LakesideCottageUE.h"
#include "Misc/CommandLine.h"
#include "Misc/Crc.h"
#include "Misc/FileHelper.h"
#include "Misc/Parse.h"
#include "TimerManager.h"

namespace
{
	// On-disk layout: magic "LKSC" + version + payload size + payload CRC32 +
	// SaveGame payload. The header lets LoadFromDisk reject truncated or
	// corrupted files BEFORE handing bytes to the object deserializer, which
	// asserts (and crashes the editor) on garbage input.
	constexpr const char* SaveMagic = "LKSC";
	constexpr uint32 SaveFormatVersion = 1;
	constexpr int32 SaveHeaderBytes = 16;

	FString SanitizeSlotName(const FString& Raw)
	{
		FString Clean = Raw;
		Clean.ReplaceInline(TEXT("\\"), TEXT("_"), ESearchCase::CaseSensitive);
		Clean.ReplaceInline(TEXT("/"), TEXT("_"), ESearchCase::CaseSensitive);
		Clean.ReplaceInline(TEXT(":"), TEXT("_"), ESearchCase::CaseSensitive);
		Clean.TrimStartAndEndInline();
		return Clean.IsEmpty() ? FString(TEXT("LakesideSave01")) : Clean;
	}
}

void ULakesideSaveGameSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	SlotName = ResolveSlotName();
	EnsureData();
	bLoadedSave = LoadFromDisk();
	UE_LOG(LogLakeside, Log, TEXT("SaveGameSubsystem: slot=%s balance=%d toolLevel=%d commission=%d beacon=%d"),
		*SlotName, GetBalance(), GetToolLevel(), (int32)GetCommissionState(), IsBeaconLit() ? 1 : 0);
}

void ULakesideSaveGameSubsystem::OnWorldBeginPlay(UWorld& InWorld)
{
	Super::OnWorldBeginPlay(InWorld);
	if (!ApplyBeaconState() || !ApplyPierLightingState() || !ApplyLakeHouse2LightingState())
	{
		BeaconRetryCount = 0;
		InWorld.GetTimerManager().SetTimer(BeaconRetryTimer, this, &ULakesideSaveGameSubsystem::RetryApplyBeacon, 0.6f, true);
	}
}

void ULakesideSaveGameSubsystem::RetryApplyBeacon()
{
	UWorld* World = GetWorld();
	if (!World || (ApplyBeaconState() && ApplyPierLightingState() && ApplyLakeHouse2LightingState()) || ++BeaconRetryCount >= 8)
	{
		if (World)
		{
			World->GetTimerManager().ClearTimer(BeaconRetryTimer);
		}
		if (!ApplyBeaconState())
		{
			UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: Horizon Beacon actors (ShedLight_Main / Shed_WindowGlow) not found after retries"));
		}
		if (!ApplyPierLightingState())
		{
			UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: pier lamp actors (PierLamp_Light_N) not found after retries"));
		}
		if (!ApplyLakeHouse2LightingState())
		{
			UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: LakeHouse2 light actors (LakeHouse2_LightRect) not found after retries"));
		}
	}
}

void ULakesideSaveGameSubsystem::EnsureData()
{
	if (!SaveData)
	{
		SaveData = NewObject<ULakesideSaveGame>(this, TEXT("LakesideSaveData"));
	}
}

FString ULakesideSaveGameSubsystem::ResolveSlotName() const
{
	FString Value;
	if (FParse::Value(FCommandLine::Get(), TEXT("LakesideSave="), Value))
	{
		return SanitizeSlotName(Value);
	}
	return TEXT("LakesideSave01");
}

FString ULakesideSaveGameSubsystem::GetFinalSavePath() const
{
	return FPaths::ProjectSavedDir() / TEXT("SaveGames") / (SlotName + TEXT(".sav"));
}

FString ULakesideSaveGameSubsystem::GetTempSavePath() const
{
	return FPaths::ProjectSavedDir() / TEXT("SaveGames") / (SlotName + TEXT(".tmp"));
}

void ULakesideSaveGameSubsystem::SetForceSaveFailureForTest(bool bForce)
{
	const bool bAllowed = FParse::Param(FCommandLine::Get(), TEXT("AgentMode")) && SlotName == TEXT("DisplayTrial");
	if (bForce && !bAllowed)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: QA save-failure hook ignored outside AgentMode DisplayTrial slot (slot=%s)"), *SlotName);
		bForceSaveFailureForTest = false;
		return;
	}
	bForceSaveFailureForTest = bForce;
}

bool ULakesideSaveGameSubsystem::SaveToDisk()
{
	EnsureData();
	if (bForceSaveFailureForTest)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: SaveToDisk forced to fail by QA test hook"));
		return false;
	}
	TArray<uint8> Payload;
	if (!UGameplayStatics::SaveGameToMemory(SaveData, Payload) || Payload.Num() == 0)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: SaveGameToMemory failed"));
		return false;
	}

	TArray<uint8> Bytes;
	Bytes.SetNumUninitialized(SaveHeaderBytes + Payload.Num());
	FMemory::Memcpy(Bytes.GetData(), SaveMagic, 4);
	*reinterpret_cast<uint32*>(Bytes.GetData() + 4) = SaveFormatVersion;
	*reinterpret_cast<uint32*>(Bytes.GetData() + 8) = static_cast<uint32>(Payload.Num());
	*reinterpret_cast<uint32*>(Bytes.GetData() + 12) = FCrc::MemCrc32(Payload.GetData(), Payload.Num());
	FMemory::Memcpy(Bytes.GetData() + SaveHeaderBytes, Payload.GetData(), Payload.Num());

	const FString Dir = FPaths::ProjectSavedDir() / TEXT("SaveGames");
	IFileManager& FM = IFileManager::Get();
	FM.MakeDirectory(*Dir, true);

	const FString TempPath = GetTempSavePath();
	const FString FinalPath = GetFinalSavePath();
	if (!FFileHelper::SaveArrayToFile(Bytes, *TempPath))
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: writing temp save failed: %s"), *TempPath);
		return false;
	}
	if (!FM.Move(*FinalPath, *TempPath, true, true))
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: atomic move failed: %s"), *FinalPath);
		FM.Delete(*TempPath);
		return false;
	}
	return true;
}

bool ULakesideSaveGameSubsystem::LoadFromDisk()
{
	EnsureData();
	const FString FinalPath = GetFinalSavePath();
	if (!IFileManager::Get().FileExists(*FinalPath))
	{
		return false;
	}

	TArray<uint8> Bytes;
	if (!FFileHelper::LoadFileToArray(Bytes, *FinalPath) || Bytes.Num() == 0)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: reading save failed, keeping defaults: %s"), *FinalPath);
		QuarantineCorruptSave(FinalPath);
		return false;
	}

	const bool bHeaderValid = Bytes.Num() >= SaveHeaderBytes
		&& FMemory::Memcmp(Bytes.GetData(), SaveMagic, 4) == 0
		&& *reinterpret_cast<const uint32*>(Bytes.GetData() + 4) == SaveFormatVersion
		&& *reinterpret_cast<const uint32*>(Bytes.GetData() + 8) == static_cast<uint32>(Bytes.Num() - SaveHeaderBytes)
		&& *reinterpret_cast<const uint32*>(Bytes.GetData() + 12) == FCrc::MemCrc32(Bytes.GetData() + SaveHeaderBytes, Bytes.Num() - SaveHeaderBytes);
	if (!bHeaderValid)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: save header check failed, keeping defaults: %s"), *FinalPath);
		QuarantineCorruptSave(FinalPath);
		return false;
	}

	TArray<uint8> Payload;
	Payload.SetNumUninitialized(Bytes.Num() - SaveHeaderBytes);
	FMemory::Memcpy(Payload.GetData(), Bytes.GetData() + SaveHeaderBytes, Payload.Num());

	USaveGame* Loaded = UGameplayStatics::LoadGameFromMemory(Payload);
	ULakesideSaveGame* Typed = Cast<ULakesideSaveGame>(Loaded);
	if (!Typed)
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: save is not a Lakeside save, keeping defaults: %s"), *FinalPath);
		QuarantineCorruptSave(FinalPath);
		return false;
	}

	// Keep our own instance (referenced by UPROPERTY) and copy the payload into it.
	SaveData->Balance = FMath::Max(0, Typed->Balance);
	SaveData->ToolLevel = FMath::Clamp(Typed->ToolLevel, 1, 2);
	SaveData->CommissionState = Typed->CommissionState;
	SaveData->bBeaconLit = Typed->bBeaconLit;
	SaveData->LastBasePayout = FMath::Max(0, Typed->LastBasePayout);
	SaveData->LastBonusPayout = FMath::Max(0, Typed->LastBonusPayout);
	SaveData->Furniture = Typed->Furniture;
	for (FLakesideSavedFurniture& Record : SaveData->Furniture)
	{
		Record.PaidPrice = FMath::Max(0, Record.PaidPrice);
	}
	SaveData->CompletedTargets = Typed->CompletedTargets;
	SaveData->PaintedWalls = Typed->PaintedWalls;
	SaveData->SelectedPaintIndex = FMath::Max(0, Typed->SelectedPaintIndex);
	SaveData->BrightnessOffsetEV = FMath::Clamp(Typed->BrightnessOffsetEV, -1.5f, 1.0f);
	SaveData->ContrastScale = FMath::Clamp(Typed->ContrastScale, 0.90f, 1.20f);
	SaveData->CommissionRecords = Typed->CommissionRecords;
	for (FLakesideCommissionRecord& Record : SaveData->CommissionRecords)
	{
		Record.LastBasePayout = FMath::Max(0, Record.LastBasePayout);
		Record.LastBonusPayout = FMath::Max(0, Record.LastBonusPayout);
	}
	SaveData->bPierLit = Typed->bPierLit;
	SaveData->bLakeHouse2Lit = Typed->bLakeHouse2Lit;
	return true;
}

void ULakesideSaveGameSubsystem::QuarantineCorruptSave(const FString& FinalPath)
{
	// Move an unreadable save aside instead of letting the next successful
	// write silently overwrite it, so the original bytes stay recoverable.
	const FString CorruptPath = FPaths::ProjectSavedDir() / TEXT("SaveGames") / (SlotName + TEXT(".corrupt"));
	if (IFileManager::Get().Move(*CorruptPath, *FinalPath, true, false))
	{
		UE_LOG(LogLakeside, Warning, TEXT("SaveGameSubsystem: corrupt save quarantined to %s"), *CorruptPath);
	}
}

void ULakesideSaveGameSubsystem::ResetSaveData()
{
	EnsureData();
	SaveData->Balance = 160;
	SaveData->ToolLevel = 1;
	SaveData->CommissionState = ELakesideCommissionState::NotAccepted;
	SaveData->bBeaconLit = false;
	SaveData->LastBasePayout = 0;
	SaveData->LastBonusPayout = 0;
	SaveData->Furniture.Reset();
	SaveData->CompletedTargets.Reset();
	SaveData->PaintedWalls.Reset();
	SaveData->SelectedPaintIndex = 0;
	SaveData->CommissionRecords.Reset();
	SaveData->bPierLit = false;
	SaveData->bLakeHouse2Lit = false;
	SaveToDisk();
	UE_LOG(LogLakeside, Log, TEXT("SaveGameSubsystem: save reset (slot=%s)"), *SlotName);
}

int32 ULakesideSaveGameSubsystem::GetBalance() const
{
	return SaveData ? SaveData->Balance : 160;
}

void ULakesideSaveGameSubsystem::SetBalance(int32 NewBalance, bool bSave)
{
	EnsureData();
	SaveData->Balance = FMath::Max(0, NewBalance);
	if (bSave)
	{
		SaveToDisk();
	}
}

int32 ULakesideSaveGameSubsystem::GetToolLevel() const
{
	return SaveData ? FMath::Max(1, SaveData->ToolLevel) : 1;
}

void ULakesideSaveGameSubsystem::SetToolLevel(int32 NewLevel, bool bSave)
{
	EnsureData();
	SaveData->ToolLevel = FMath::Clamp(NewLevel, 1, 2);
	if (bSave)
	{
		SaveToDisk();
	}
}

ELakesideCommissionState ULakesideSaveGameSubsystem::GetCommissionState() const
{
	return SaveData ? SaveData->CommissionState : ELakesideCommissionState::NotAccepted;
}

void ULakesideSaveGameSubsystem::SetCommissionState(ELakesideCommissionState NewState, int32 BasePayout, int32 BonusPayout, bool bSave)
{
	EnsureData();
	SaveData->CommissionState = NewState;
	if (BasePayout > 0)
	{
		SaveData->LastBasePayout = BasePayout;
	}
	if (BonusPayout > 0 || NewState == ELakesideCommissionState::Delivered)
	{
		SaveData->LastBonusPayout = BonusPayout;
	}
	// Keep the shed_cleanup ledger row in step with the flat mirror.
	{
		FLakesideCommissionRecord* Record = SaveData->CommissionRecords.FindByPredicate(
			[](const FLakesideCommissionRecord& Row) { return Row.Id == TEXT("shed_cleanup"); });
		if (!Record)
		{
			FLakesideCommissionRecord NewRow;
			NewRow.Id = TEXT("shed_cleanup");
			SaveData->CommissionRecords.Add(NewRow);
			Record = &SaveData->CommissionRecords.Last();
		}
		Record->State = NewState;
		if (BasePayout > 0)
		{
			Record->LastBasePayout = BasePayout;
		}
		if (BonusPayout > 0 || NewState == ELakesideCommissionState::Delivered)
		{
			Record->LastBonusPayout = BonusPayout;
		}
	}
	if (bSave)
	{
		SaveToDisk();
	}
}

bool ULakesideSaveGameSubsystem::IsBeaconLit() const
{
	return SaveData && SaveData->bBeaconLit;
}

void ULakesideSaveGameSubsystem::SetBeaconLit(bool bLit, bool bSave)
{
	EnsureData();
	SaveData->bBeaconLit = bLit;
	if (bSave)
	{
		SaveToDisk();
	}
}

int32 ULakesideSaveGameSubsystem::GetLastBasePayout() const
{
	return SaveData ? SaveData->LastBasePayout : 0;
}

int32 ULakesideSaveGameSubsystem::GetLastBonusPayout() const
{
	return SaveData ? SaveData->LastBonusPayout : 0;
}

ELakesideCommissionState ULakesideSaveGameSubsystem::GetCommissionStateById(FName CommissionId) const
{
	if (!SaveData || CommissionId.IsNone())
	{
		return ELakesideCommissionState::NotAccepted;
	}
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return SaveData->CommissionState;
	}
	const FLakesideCommissionRecord* Record = SaveData->CommissionRecords.FindByPredicate(
		[CommissionId](const FLakesideCommissionRecord& Row) { return Row.Id == CommissionId; });
	return Record ? Record->State : ELakesideCommissionState::NotAccepted;
}

void ULakesideSaveGameSubsystem::SetCommissionRecordById(FName CommissionId, ELakesideCommissionState NewState, int32 BasePayout, int32 BonusPayout, bool bSave)
{
	EnsureData();
	if (CommissionId.IsNone())
	{
		return;
	}
	if (CommissionId == TEXT("shed_cleanup"))
	{
		SetCommissionState(NewState, BasePayout, BonusPayout, bSave);
		return;
	}
	FLakesideCommissionRecord* Record = SaveData->CommissionRecords.FindByPredicate(
		[CommissionId](const FLakesideCommissionRecord& Row) { return Row.Id == CommissionId; });
	if (!Record)
	{
		FLakesideCommissionRecord NewRow;
		NewRow.Id = CommissionId;
		SaveData->CommissionRecords.Add(NewRow);
		Record = &SaveData->CommissionRecords.Last();
	}
	Record->State = NewState;
	if (BasePayout > 0)
	{
		Record->LastBasePayout = BasePayout;
	}
	if (BonusPayout > 0 || NewState == ELakesideCommissionState::Delivered)
	{
		Record->LastBonusPayout = BonusPayout;
	}
	if (bSave)
	{
		SaveToDisk();
	}
}

int32 ULakesideSaveGameSubsystem::GetCommissionLastBasePayoutById(FName CommissionId) const
{
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return GetLastBasePayout();
	}
	if (!SaveData || CommissionId.IsNone())
	{
		return 0;
	}
	const FLakesideCommissionRecord* Record = SaveData->CommissionRecords.FindByPredicate(
		[CommissionId](const FLakesideCommissionRecord& Row) { return Row.Id == CommissionId; });
	return Record ? Record->LastBasePayout : 0;
}

int32 ULakesideSaveGameSubsystem::GetCommissionLastBonusPayoutById(FName CommissionId) const
{
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return GetLastBonusPayout();
	}
	if (!SaveData || CommissionId.IsNone())
	{
		return 0;
	}
	const FLakesideCommissionRecord* Record = SaveData->CommissionRecords.FindByPredicate(
		[CommissionId](const FLakesideCommissionRecord& Row) { return Row.Id == CommissionId; });
	return Record ? Record->LastBonusPayout : 0;
}

bool ULakesideSaveGameSubsystem::IsPierLit() const
{
	return SaveData && SaveData->bPierLit;
}

void ULakesideSaveGameSubsystem::SetPierLit(bool bLit, bool bSave)
{
	EnsureData();
	SaveData->bPierLit = bLit;
	if (bSave)
	{
		SaveToDisk();
	}
}

bool ULakesideSaveGameSubsystem::IsLakeHouse2Lit() const
{
	return SaveData && SaveData->bLakeHouse2Lit;
}

void ULakesideSaveGameSubsystem::SetLakeHouse2Lit(bool bLit, bool bSave)
{
	EnsureData();
	SaveData->bLakeHouse2Lit = bLit;
	if (bSave)
	{
		SaveToDisk();
	}
}

FLakesideSaveSnapshot ULakesideSaveGameSubsystem::CaptureSaveSnapshot() const
{
	FLakesideSaveSnapshot Snapshot;
	if (SaveData)
	{
		Snapshot.Balance = SaveData->Balance;
		Snapshot.ToolLevel = SaveData->ToolLevel;
		Snapshot.CommissionState = SaveData->CommissionState;
		Snapshot.bBeaconLit = SaveData->bBeaconLit;
		Snapshot.LastBasePayout = SaveData->LastBasePayout;
		Snapshot.LastBonusPayout = SaveData->LastBonusPayout;
		Snapshot.Furniture = SaveData->Furniture;
		Snapshot.CompletedTargets = SaveData->CompletedTargets;
		Snapshot.PaintedWalls = SaveData->PaintedWalls;
		Snapshot.SelectedPaintIndex = SaveData->SelectedPaintIndex;
		Snapshot.BrightnessOffsetEV = SaveData->BrightnessOffsetEV;
		Snapshot.ContrastScale = SaveData->ContrastScale;
		Snapshot.CommissionRecords = SaveData->CommissionRecords;
		Snapshot.bPierLit = SaveData->bPierLit;
		Snapshot.bLakeHouse2Lit = SaveData->bLakeHouse2Lit;
	}
	return Snapshot;
}

void ULakesideSaveGameSubsystem::RestoreSaveSnapshot(const FLakesideSaveSnapshot& Snapshot)
{
	EnsureData();
	SaveData->Balance = Snapshot.Balance;
	SaveData->ToolLevel = Snapshot.ToolLevel;
	SaveData->CommissionState = Snapshot.CommissionState;
	SaveData->bBeaconLit = Snapshot.bBeaconLit;
	SaveData->LastBasePayout = Snapshot.LastBasePayout;
	SaveData->LastBonusPayout = Snapshot.LastBonusPayout;
	SaveData->Furniture = Snapshot.Furniture;
	SaveData->CompletedTargets = Snapshot.CompletedTargets;
	SaveData->PaintedWalls = Snapshot.PaintedWalls;
	SaveData->SelectedPaintIndex = Snapshot.SelectedPaintIndex;
	SaveData->BrightnessOffsetEV = Snapshot.BrightnessOffsetEV;
	SaveData->ContrastScale = Snapshot.ContrastScale;
	SaveData->CommissionRecords = Snapshot.CommissionRecords;
	SaveData->bPierLit = Snapshot.bPierLit;
	SaveData->bLakeHouse2Lit = Snapshot.bLakeHouse2Lit;
}

const TArray<FLakesideSavedFurniture>& ULakesideSaveGameSubsystem::GetFurnitureRecords() const
{
	static const TArray<FLakesideSavedFurniture> Empty;
	return SaveData ? SaveData->Furniture : Empty;
}

void ULakesideSaveGameSubsystem::SyncFurnitureRecords(const TArray<FLakesideSavedFurniture>& Records)
{
	EnsureData();
	SaveData->Furniture = Records;
	SaveToDisk();
}

bool ULakesideSaveGameSubsystem::TrySyncFurnitureRecords(const TArray<FLakesideSavedFurniture>& Records)
{
	EnsureData();
	SaveData->Furniture = Records;
	return SaveToDisk();
}

const TArray<FName>& ULakesideSaveGameSubsystem::GetCompletedTargets() const
{
	static const TArray<FName> Empty;
	return SaveData ? SaveData->CompletedTargets : Empty;
}

void ULakesideSaveGameSubsystem::SetCompletedTargets(const TArray<FName>& Targets, bool bSave)
{
	EnsureData();
	SaveData->CompletedTargets = Targets;
	if (bSave)
	{
		SaveToDisk();
	}
}

const TArray<FLakesideSavedWallPaint>& ULakesideSaveGameSubsystem::GetWallPaintRecords() const
{
	static const TArray<FLakesideSavedWallPaint> Empty;
	return SaveData ? SaveData->PaintedWalls : Empty;
}

const FLakesideSavedWallPaint* ULakesideSaveGameSubsystem::FindWallPaintRecord(FName WallId) const
{
	if (!SaveData || WallId.IsNone())
	{
		return nullptr;
	}
	return SaveData->PaintedWalls.FindByPredicate([WallId](const FLakesideSavedWallPaint& Record)
	{
		return Record.WallId == WallId;
	});
}

void ULakesideSaveGameSubsystem::SyncWallPaintRecords(const TArray<FLakesideSavedWallPaint>& Records, bool bSave)
{
	EnsureData();
	SaveData->PaintedWalls = Records;
	if (bSave)
	{
		SaveToDisk();
	}
}

int32 ULakesideSaveGameSubsystem::GetSelectedPaintIndex() const
{
	return SaveData ? FMath::Max(0, SaveData->SelectedPaintIndex) : 0;
}

void ULakesideSaveGameSubsystem::SetSelectedPaintIndex(int32 NewIndex, bool bSave)
{
	EnsureData();
	SaveData->SelectedPaintIndex = FMath::Max(0, NewIndex);
	if (bSave)
	{
		SaveToDisk();
	}
}

float ULakesideSaveGameSubsystem::GetBrightnessOffsetEV() const
{
	return SaveData ? FMath::Clamp(SaveData->BrightnessOffsetEV, -1.5f, 1.0f) : 0.0f;
}

void ULakesideSaveGameSubsystem::SetBrightnessOffsetEV(float OffsetEV, bool bSave)
{
	EnsureData();
	SaveData->BrightnessOffsetEV = FMath::Clamp(OffsetEV, -1.5f, 1.0f);
	if (bSave)
	{
		SaveToDisk();
	}
}

float ULakesideSaveGameSubsystem::GetContrastScale() const
{
	return SaveData ? FMath::Clamp(SaveData->ContrastScale, 0.90f, 1.20f) : 1.04f;
}

void ULakesideSaveGameSubsystem::SetContrastScale(float Scale, bool bSave)
{
	EnsureData();
	SaveData->ContrastScale = FMath::Clamp(Scale, 0.90f, 1.20f);
	if (bSave)
	{
		SaveToDisk();
	}
}

bool ULakesideSaveGameSubsystem::ApplyBeaconState()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return false;
	}

	const bool bLit = IsBeaconLit();
	bool bFoundLight = false;
	bool bFoundGlow = false;

	for (TActorIterator<AActor> It(World); It; ++It)
	{
		AActor* Actor = *It;
		if (!IsValid(Actor))
		{
			continue;
		}
		const FString Label = Actor->GetActorNameOrLabel();
		if (Label == TEXT("ShedLight_Main"))
		{
			if (UPointLightComponent* Lamp = Actor->FindComponentByClass<UPointLightComponent>())
			{
				Lamp->SetVisibility(bLit, true);
				Lamp->SetIntensity(bLit ? 26.0f : 0.0f);
				Lamp->MarkRenderStateDirty();
				bFoundLight = true;
			}
		}
		else if (Label == TEXT("Shed_WindowGlow"))
		{
			Actor->SetActorHiddenInGame(!bLit);
			bFoundGlow = true;
		}
	}

	return bFoundLight && bFoundGlow;
}

bool ULakesideSaveGameSubsystem::ApplyPierLightingState()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return false;
	}

	const bool bLit = IsPierLit();
	int32 FoundLights = 0;

	for (TActorIterator<AActor> It(World); It; ++It)
	{
		AActor* Actor = *It;
		if (!IsValid(Actor))
		{
			continue;
		}
		const FString Label = Actor->GetActorNameOrLabel();
		if (Label.StartsWith(TEXT("PierLamp_Light_")))
		{
			if (UPointLightComponent* Lamp = Actor->FindComponentByClass<UPointLightComponent>())
			{
				Lamp->SetVisibility(bLit, true);
				Lamp->SetIntensity(bLit ? 26.0f : 0.0f);
				Lamp->MarkRenderStateDirty();
				++FoundLights;
			}
		}
		else if (Label.StartsWith(TEXT("PierLamp_Glow_")))
		{
			// The cap always rests on a solid shade: dark smoked glass while the
			// pier job is open, warm emissive once the lamps burn steady.
			Actor->SetActorHiddenInGame(false);
			if (UStaticMeshComponent* GlowMesh = Actor->FindComponentByClass<UStaticMeshComponent>())
			{
				UMaterialInterface* ShadeMat = LoadObject<UMaterialInterface>(
					nullptr,
					bLit ? TEXT("/Game/Materials/M_Lodge_LampGlow.M_Lodge_LampGlow")
						 : TEXT("/Game/Materials/M_PierLampOff.M_PierLampOff"));
				if (ShadeMat)
				{
					GlowMesh->SetMaterial(0, ShadeMat);
				}
				else if (UMaterialInterface* BaseMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_Solid.M_Reno_Solid")))
				{
					// Headless-built maps may lack the dedicated assets: fall back
					// to a dynamic instance (smoked glass dark, or warm lit shade).
					if (UMaterialInstanceDynamic* ShadeMID = UMaterialInstanceDynamic::Create(BaseMat, Actor))
					{
						ShadeMID->SetVectorParameterValue(TEXT("Color"),
							bLit ? FLinearColor(1.0f, 0.82f, 0.52f, 1.0f) : FLinearColor(0.13f, 0.115f, 0.09f, 1.0f));
						ShadeMID->SetScalarParameterValue(TEXT("Roughness"), bLit ? 0.45f : 0.32f);
						GlowMesh->SetMaterial(0, ShadeMID);
					}
				}
			}
		}
	}

	return FoundLights > 0;
}

bool ULakesideSaveGameSubsystem::ApplyLakeHouse2LightingState()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return false;
	}

	const bool bLit = IsLakeHouse2Lit();
	int32 FoundLights = 0;

	const auto ApplyLight = [&FoundLights](AActor* Actor, float Intensity, const FColor& Color)
	{
		if (URectLightComponent* Rect = Actor->FindComponentByClass<URectLightComponent>())
		{
			Rect->SetLightColor(Color);
			Rect->SetIntensity(Intensity);
			Rect->SetVisibility(true, true);
			Rect->MarkRenderStateDirty();
			++FoundLights;
			return;
		}
		if (UPointLightComponent* Point = Actor->FindComponentByClass<UPointLightComponent>())
		{
			Point->SetLightColor(Color);
			Point->SetIntensity(Intensity);
			Point->SetVisibility(true, true);
			Point->MarkRenderStateDirty();
			++FoundLights;
		}
	};

	const auto ApplyShade = [this, bLit](AActor* Actor)
	{
		Actor->SetActorHiddenInGame(false);
		if (UStaticMeshComponent* ShadeMesh = Actor->FindComponentByClass<UStaticMeshComponent>())
		{
			UMaterialInterface* ShadeMat = LoadObject<UMaterialInterface>(
				nullptr,
				bLit ? TEXT("/Game/Materials/M_Lodge_LampGlow.M_Lodge_LampGlow")
					 : TEXT("/Game/Materials/M_PierLampOff.M_PierLampOff"));
			if (ShadeMat)
			{
				ShadeMesh->SetMaterial(0, ShadeMat);
			}
			else if (UMaterialInterface* BaseMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_Solid.M_Reno_Solid")))
			{
				if (UMaterialInstanceDynamic* ShadeMID = UMaterialInstanceDynamic::Create(BaseMat, Actor))
				{
					ShadeMID->SetVectorParameterValue(TEXT("Color"),
						bLit ? FLinearColor(1.0f, 0.82f, 0.52f, 1.0f) : FLinearColor(0.13f, 0.115f, 0.09f, 1.0f));
					ShadeMID->SetScalarParameterValue(TEXT("Roughness"), bLit ? 0.45f : 0.32f);
					ShadeMesh->SetMaterial(0, ShadeMID);
				}
			}
		}
	};

	for (TActorIterator<AActor> It(World); It; ++It)
	{
		AActor* Actor = *It;
		if (!IsValid(Actor))
		{
			continue;
		}
		const FString Label = Actor->GetActorNameOrLabel();
		if (Label == TEXT("LakeHouse2_LightRect"))
		{
			// Faint watch glow while the job is open, gentle 2700K wash after delivery.
			ApplyLight(Actor, bLit ? 9.0f : 0.8f, FColor(255, 176, 96));
		}
		else if (Label == TEXT("LakeHouse2_LightPendant"))
		{
			ApplyLight(Actor, bLit ? 18.0f : 0.0f, FColor(255, 204, 148));
		}
		else if (Label == TEXT("LakeHouse2_LightFire"))
		{
			// The hearth keeps a weak ember watch before delivery.
			ApplyLight(Actor, bLit ? 14.0f : 1.5f, FColor(255, 142, 68));
		}
		else if (Label == TEXT("LakeHouse2_DeckLight_0") || Label == TEXT("LakeHouse2_DeckLight_1"))
		{
			ApplyLight(Actor, bLit ? 10.0f : 0.0f, FColor(255, 176, 96));
		}
		else if (Label == TEXT("LakeHouse2_PendantShade") || Label == TEXT("LakeHouse2_DeckGlow_0") || Label == TEXT("LakeHouse2_DeckGlow_1"))
		{
			ApplyShade(Actor);
		}
	}

	return FoundLights > 0;
}

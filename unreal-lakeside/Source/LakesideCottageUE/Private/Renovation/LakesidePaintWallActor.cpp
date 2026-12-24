#include "Renovation/LakesidePaintWallActor.h"
#include "Core/LakesideSaveGame.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesidePaintWallActor::ALakesidePaintWallActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);
}

void ALakesidePaintWallActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	BuildStrips();
}

void ALakesidePaintWallActor::BeginPlay()
{
	Super::BeginPlay();
	BuildStrips();

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterPaintWall(this);
		}
	}
}

void ALakesidePaintWallActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterPaintWall(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

void ALakesidePaintWallActor::BuildStrips()
{
	if (HasAnyFlags(RF_ClassDefaultObject))
	{
		return;
	}
	auto DiscardComponent = [](UStaticMeshComponent* Comp)
	{
		if (Comp)
		{
			Comp->DestroyComponent();
			Comp->Rename(nullptr, GetTransientPackage(), REN_DontCreateRedirectors | REN_NonTransactional);
		}
	};
	for (UStaticMeshComponent* OldComp : StripMeshes)
	{
		DiscardComponent(OldComp);
	}
	StripMeshes.Empty();
	StripMIDs.Empty();
	for (UStaticMeshComponent* OldComp : WeatheringMeshes)
	{
		DiscardComponent(OldComp);
	}
	WeatheringMeshes.Empty();
	WeatheringMIDs.Empty();
	// Also remove any stray generated components not referenced by the arrays so
	// creating named strips never triggers name-overwrite resource cleanup hitches.
	TArray<UStaticMeshComponent*> OwnedMeshes;
	GetComponents<UStaticMeshComponent>(OwnedMeshes);
	for (UStaticMeshComponent* Comp : OwnedMeshes)
	{
		if (Comp && (Comp->GetName().StartsWith(TEXT("PaintStrip_")) || Comp->GetName().StartsWith(TEXT("WallWeathering_"))))
		{
			DiscardComponent(Comp);
		}
	}
	WeatheringRemaining.Empty();
	StripProgress.Empty();
	StripWetness.Empty();
	StripPaintWorldZ.Empty();
	StripBaseColors.Empty();
	StripTargetColors.Empty();
	StripCovered.Empty();
	bFullyPainted = false;

	UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	UMaterialInterface* BaseMat = LoadWallPaintMaterial();
	if (!Cube || !BaseMat)
	{
		return;
	}

	const int32 Count = FMath::Clamp(StripCount, 2, 12);
	const float StripWidth = WallDimensions.Y / static_cast<float>(Count);
	const float HalfWidth = WallDimensions.Y * 0.5f;
	UStaticMesh* Plane = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane"));
	UMaterialInterface* DirtMat = ULakesideRenovationSubsystem::LoadDirtMaterial();

	for (int32 i = 0; i < Count; ++i)
	{
		const FString Name = FString::Printf(TEXT("PaintStrip_%d"), i);
		UStaticMeshComponent* Strip = NewObject<UStaticMeshComponent>(this, *Name);
		Strip->SetupAttachment(SceneRoot);
		Strip->SetStaticMesh(Cube);
		Strip->SetMobility(EComponentMobility::Movable);
		Strip->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
		Strip->SetCollisionResponseToAllChannels(ECR_Ignore);
		Strip->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
		Strip->SetCastShadow(false);

		const float CenterY = -HalfWidth + (static_cast<float>(i) + 0.5f) * StripWidth;
		Strip->SetRelativeLocation(FVector(0.0f, CenterY, WallDimensions.Z * 0.5f));
		Strip->SetRelativeScale3D(FVector(WallDimensions.X / 100.0f, (StripWidth + 0.15f) / 100.0f, WallDimensions.Z / 100.0f));
		Strip->RegisterComponent();

		UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, this);
		if (MID)
		{
			MID->SetVectorParameterValue(TEXT("BaseColor"), UnpaintedColor);
			MID->SetVectorParameterValue(TEXT("PaintColor"), UnpaintedColor);
			MID->SetScalarParameterValue(TEXT("PaintProgress"), 0.0f);
			MID->SetScalarParameterValue(TEXT("PaintWorldZ"), WallDimensions.Z * 0.5f);
			MID->SetScalarParameterValue(TEXT("Wetness"), 0.0f);
			Strip->SetMaterial(0, MID);
		}

		StripMeshes.Add(Strip);
		StripMIDs.Add(MID);
		StripProgress.Add(0.0f);
		StripWetness.Add(0.0f);
		StripPaintWorldZ.Add(0.0f);
		StripBaseColors.Add(UnpaintedColor);
		StripTargetColors.Add(UnpaintedColor);
		StripCovered.Add(false);
		WeatheringRemaining.Add(1.0f);

		// Uneven old marks on the paintable face. No collision or extra cleaning task.
		UMaterialInstanceDynamic* DirtMID = nullptr;
		if (Plane && DirtMat)
		{
			UStaticMeshComponent* Marks = NewObject<UStaticMeshComponent>(this,
				*FString::Printf(TEXT("WallWeathering_%d"), i));
			Marks->SetupAttachment(SceneRoot);
			Marks->SetStaticMesh(Plane);
			Marks->SetMobility(EComponentMobility::Movable);
			Marks->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			Marks->SetCastShadow(false);
			const float Height = WallDimensions.Z * (0.32f + 0.035f * ((i * 7 + 3) % 11));
			Marks->SetRelativeLocation(FVector(WallDimensions.X * 0.5f + 0.12f,
				CenterY, WallDimensions.Z * (0.25f + 0.025f * ((i * 3 + 1) % 7))));
			Marks->SetRelativeRotation(FRotator(90.0f, 0.0f, 0.0f));
			Marks->SetRelativeScale3D(FVector(Height / 100.0f, StripWidth / 100.0f, 1.0f));
			Marks->RegisterComponent();
			DirtMID = UMaterialInstanceDynamic::Create(DirtMat, this);
			DirtMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.16f, 0.13f, 0.09f));
			Marks->SetMaterial(0, DirtMID);
			WeatheringMeshes.Add(Marks);
		}
		WeatheringMIDs.Add(DirtMID);
		UpdateStripVisual(i);
	}
	SetActorTickEnabled(false);
}

UMaterialInterface* ALakesidePaintWallActor::LoadWallPaintMaterial()
{
	if (!WallPaintMaterial)
	{
		WallPaintMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Reno_PaintWall.M_Reno_PaintWall"));
	}
	bUsingFallbackMaterial = (WallPaintMaterial == nullptr);
	return bUsingFallbackMaterial ? ULakesideRenovationSubsystem::LoadSolidMaterial() : WallPaintMaterial.Get();
}

void ALakesidePaintWallActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	bool bAnyWet = false;
	for (int32 i = 0; i < StripWetness.Num(); ++i)
	{
		if (StripWetness[i] > 0.001f)
		{
			StripWetness[i] = FMath::Max(0.0f, StripWetness[i] - DeltaTime * 0.45f);
			if (StripMIDs.IsValidIndex(i) && StripMIDs[i])
			{
				StripMIDs[i]->SetScalarParameterValue(TEXT("Wetness"), StripWetness[i]);
			}
			bAnyWet = true;
		}
	}
	if (!bAnyWet)
	{
		SetActorTickEnabled(false);
	}
}

FText ALakesidePaintWallActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (IsValid(Interactor) && Interactor->GetCurrentTool() == ELakesideTool::Roller)
	{
		if (bFullyPainted)
		{
			return FText::Format(FText::FromString(TEXT("按住左键重新刷上{0}")), Interactor->GetCurrentPaintName());
		}
		const int32 Done = GetPaintedStripCount();
		const int32 Total = StripMeshes.Num() > 0 ? StripMeshes.Num() : StripCount;
		const int32 Remaining = FMath::Max(0, Total - Done);
		return FText::Format(FText::FromString(TEXT("按住左键刷上{0}\n已刷 {1} 条，还剩 {2} 条")),
			Interactor->GetCurrentPaintName(), FText::AsNumber(Done), FText::AsNumber(Remaining));
	}
	return FText::FromString(TEXT("E 换滚筒刷墙"));
}

bool ALakesidePaintWallActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return IsValid(Interactor);
}

void ALakesidePaintWallActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (IsValid(Interactor) && Interactor->GetCurrentTool() != ELakesideTool::Roller)
	{
		Interactor->SetCurrentTool(ELakesideTool::Roller);
	}
}

int32 ALakesidePaintWallActor::FindNearestStripIndex(const FVector& WorldHitPoint) const
{
	if (StripMeshes.Num() == 0)
	{
		return INDEX_NONE;
	}
	const FVector Local = GetActorTransform().InverseTransformPosition(WorldHitPoint);
	const float HalfWidth = WallDimensions.Y * 0.5f;
	const float Normalized = FMath::Clamp((Local.Y + HalfWidth) / FMath::Max(1.0f, WallDimensions.Y), 0.0f, 0.9999f);
	return FMath::Clamp(FMath::FloorToInt(Normalized * StripMeshes.Num()), 0, StripMeshes.Num() - 1);
}

bool ALakesidePaintWallActor::PaintAtWorldPoint(const FVector& WorldHitPoint, const FLinearColor& TargetColor, float DeltaTime)
{
	const int32 Index = FindNearestStripIndex(WorldHitPoint);
	if (Index == INDEX_NONE || !StripProgress.IsValidIndex(Index))
	{
		return false;
	}

	const float ContactWorldZ = WorldHitPoint.Z;

	const bool ColorChanged = !StripTargetColors[Index].Equals(TargetColor, 0.02f);
	if (ColorChanged)
	{
		StripBaseColors[Index] = FMath::Lerp(StripBaseColors[Index], StripTargetColors[Index], StripProgress[Index]);
		StripTargetColors[Index] = TargetColor;
		StripProgress[Index] = 0.0f;
	}
	if (StripProgress[Index] <= KINDA_SMALL_NUMBER || ColorChanged)
	{
		StripPaintWorldZ[Index] = ContactWorldZ;
	}
	else
	{
		StripPaintWorldZ[Index] = FMath::Lerp(StripPaintWorldZ[Index], ContactWorldZ, FMath::Clamp(DeltaTime * 10.0f, 0.0f, 1.0f));
	}
	StripWetness[Index] = 1.0f;
	if (StripMIDs.IsValidIndex(Index) && StripMIDs[Index])
	{
		StripMIDs[Index]->SetScalarParameterValue(TEXT("Wetness"), 1.0f);
	}
	SetActorTickEnabled(true);

	const float PreviousProgress = StripProgress[Index];
	StripProgress[Index] = FMath::Clamp(StripProgress[Index] + DeltaTime * 2.4f, 0.0f, 1.0f);
	if (StripProgress[Index] >= 0.99f)
	{
		StripProgress[Index] = 1.0f;
		StripCovered[Index] = true;
	}
	UpdateStripVisual(Index);

	if (ColorChanged || StripProgress[Index] > PreviousProgress)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->ScheduleWallPaintSave();
			}
		}
	}

	const bool bWasComplete = bFullyPainted;
	bFullyPainted = (StripMeshes.Num() > 0 && GetPaintedStripCount() == StripMeshes.Num());
	if (!bWasComplete && bFullyPainted)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->NotifyWallPainted(this);
			}
		}
		return true;
	}
	return false;
}

void ALakesidePaintWallActor::PaintWholeWallInstant(const FLinearColor& TargetColor, bool bSilent)
{
	for (int32 i = 0; i < StripProgress.Num(); ++i)
	{
		StripProgress[i] = 1.0f;
		StripWetness[i] = 0.0f;
		StripPaintWorldZ[i] = GetActorTransform().TransformPosition(FVector(0, 0, WallDimensions.Z * 0.5f)).Z;
		StripBaseColors[i] = TargetColor;
		StripTargetColors[i] = TargetColor;
		StripCovered[i] = true;
		UpdateStripVisual(i);
	}
	const bool bWasComplete = bFullyPainted;
	bFullyPainted = true;
	if (!bSilent && !bWasComplete)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->NotifyWallPainted(this);
			}
		}
	}
}

void ALakesidePaintWallActor::ResetWallState()
{
	bFullyPainted = false;
	for (int32 i = 0; i < StripProgress.Num(); ++i)
	{
		StripProgress[i] = 0.0f;
		StripWetness[i] = 0.0f;
		StripPaintWorldZ[i] = GetActorTransform().TransformPosition(FVector(0, 0, WallDimensions.Z * 0.5f)).Z;
		WeatheringRemaining[i] = 1.0f;
		StripBaseColors[i] = UnpaintedColor;
		StripTargetColors[i] = UnpaintedColor;
		StripCovered[i] = false;
		UpdateStripVisual(i);
	}
}

int32 ALakesidePaintWallActor::GetPaintedStripCount() const
{
	int32 Done = 0;
	for (bool bCovered : StripCovered)
	{
		if (bCovered)
		{
			Done++;
		}
	}
	return Done;
}

float ALakesidePaintWallActor::GetStripProgress(int32 Index) const
{
	return StripProgress.IsValidIndex(Index) ? StripProgress[Index] : 0.0f;
}

bool ALakesidePaintWallActor::IsStripCovered(int32 Index) const
{
	return StripCovered.IsValidIndex(Index) ? StripCovered[Index] : false;
}

FLinearColor ALakesidePaintWallActor::GetStripVisualColor(int32 Index) const
{
	if (StripMIDs.IsValidIndex(Index) && StripMIDs[Index])
	{
		const FLinearColor Base = StripMIDs[Index]->K2_GetVectorParameterValue(TEXT("BaseColor"));
		const FLinearColor Paint = StripMIDs[Index]->K2_GetVectorParameterValue(TEXT("PaintColor"));
		const float P = StripMIDs[Index]->K2_GetScalarParameterValue(TEXT("PaintProgress"));
		return FMath::Lerp(Base, Paint, P);
	}
	return StripProgress.IsValidIndex(Index) && StripBaseColors.IsValidIndex(Index) && StripTargetColors.IsValidIndex(Index)
		? FMath::Lerp(StripBaseColors[Index], StripTargetColors[Index], StripProgress[Index])
		: UnpaintedColor;
}

FLakesideSavedWallPaint ALakesidePaintWallActor::CapturePaintState(FName WallId) const
{
	FLakesideSavedWallPaint Record;
	Record.WallId = WallId;
	Record.StripProgress = StripProgress;
	Record.StripCovered = StripCovered;
	Record.StripBaseColors = StripBaseColors;
	Record.StripTargetColors = StripTargetColors;
	Record.WeatheringRemaining = WeatheringRemaining;
	return Record;
}

void ALakesidePaintWallActor::RestorePaintState(const FLakesideSavedWallPaint& Record)
{
	const int32 N = StripProgress.Num();
	for (int32 i = 0; i < N; ++i)
	{
		StripProgress[i] = Record.StripProgress.IsValidIndex(i) ? FMath::Clamp(Record.StripProgress[i], 0.0f, 1.0f) : 0.0f;
		StripCovered[i] = Record.StripCovered.IsValidIndex(i) ? Record.StripCovered[i] : (StripProgress[i] >= 0.99f);
		StripBaseColors[i] = Record.StripBaseColors.IsValidIndex(i) ? Record.StripBaseColors[i] : UnpaintedColor;
		StripTargetColors[i] = Record.StripTargetColors.IsValidIndex(i) ? Record.StripTargetColors[i] : StripBaseColors[i];
		StripWetness[i] = 0.0f;
		StripPaintWorldZ[i] = GetActorTransform().TransformPosition(FVector(0, 0, WallDimensions.Z * 0.5f)).Z;
		WeatheringRemaining[i] = Record.WeatheringRemaining.IsValidIndex(i)
			? FMath::Clamp(Record.WeatheringRemaining[i], 0.0f, 1.0f)
			: (StripCovered[i] ? 0.0f : 1.0f - StripProgress[i]);
		UpdateStripVisual(i);
	}
	bFullyPainted = (N > 0 && GetPaintedStripCount() == N);
}

void ALakesidePaintWallActor::UpdateStripVisual(int32 Index)
{
	if (!StripMIDs.IsValidIndex(Index) || !StripMIDs[Index])
	{
		return;
	}
	StripMIDs[Index]->SetVectorParameterValue(TEXT("BaseColor"), StripBaseColors[Index]);
	StripMIDs[Index]->SetVectorParameterValue(TEXT("PaintColor"), StripTargetColors[Index]);
	StripMIDs[Index]->SetScalarParameterValue(TEXT("PaintProgress"), StripProgress[Index]);
	StripMIDs[Index]->SetScalarParameterValue(TEXT("PaintWorldZ"), StripPaintWorldZ[Index]);
	if (bUsingFallbackMaterial)
	{
		StripMIDs[Index]->SetVectorParameterValue(TEXT("Color"), FMath::Lerp(StripBaseColors[Index], StripTargetColors[Index], StripProgress[Index]));
	}
	// Once covered, old marks stay gone even when the player chooses another color.
	const float Coverage = StripCovered[Index] ? 1.0f : StripProgress[Index];
	WeatheringRemaining[Index] = FMath::Min(WeatheringRemaining[Index], 1.0f - Coverage);
	if (WeatheringMIDs.IsValidIndex(Index) && WeatheringMIDs[Index])
	{
		WeatheringMIDs[Index]->SetScalarParameterValue(TEXT("Opacity"), WeatheringRemaining[Index] * 0.75f);
	}
	if (WeatheringMeshes.IsValidIndex(Index))
	{
		WeatheringMeshes[Index]->SetVisibility(WeatheringRemaining[Index] > KINDA_SMALL_NUMBER);
	}
}

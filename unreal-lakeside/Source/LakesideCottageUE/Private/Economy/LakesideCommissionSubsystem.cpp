#include "Economy/LakesideCommissionSubsystem.h"
#include "Core/LakesideAudioSubsystem.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Engine/World.h"
#include "LakesideCottageUE.h"
#include "Renovation/LakesideRenovationSubsystem.h"

void ULakesideCommissionSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	Collection.InitializeDependency<ULakesideSaveGameSubsystem>();
	Collection.InitializeDependency<ULakesideWalletSubsystem>();
	Collection.InitializeDependency<ULakesideRenovationSubsystem>();
}

ULakesideSaveGameSubsystem* ULakesideCommissionSubsystem::ResolveSaveSubsystem() const
{
	if (ULakesideSaveGameSubsystem* Existing = BoundSaveSubsystem.Get())
	{
		return Existing;
	}
	UWorld* World = GetWorld();
	ULakesideSaveGameSubsystem* Sub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	if (Sub)
	{
		BoundSaveSubsystem = Sub;
	}
	return Sub;
}

ULakesideWalletSubsystem* ULakesideCommissionSubsystem::ResolveWalletSubsystem() const
{
	if (ULakesideWalletSubsystem* Existing = BoundWalletSubsystem.Get())
	{
		return Existing;
	}
	UWorld* World = GetWorld();
	ULakesideWalletSubsystem* Sub = World ? World->GetSubsystem<ULakesideWalletSubsystem>() : nullptr;
	if (Sub)
	{
		BoundWalletSubsystem = Sub;
	}
	return Sub;
}

ULakesideRenovationSubsystem* ULakesideCommissionSubsystem::ResolveRenovationSubsystem() const
{
	if (ULakesideRenovationSubsystem* Existing = BoundRenovationSubsystem.Get())
	{
		return Existing;
	}
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (Sub)
	{
		BoundRenovationSubsystem = Sub;
	}
	return Sub;
}

ELakesideCommissionState ULakesideCommissionSubsystem::GetState() const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetCommissionState() : ELakesideCommissionState::NotAccepted;
}

bool ULakesideCommissionSubsystem::IsAccepted() const
{
	return GetState() == ELakesideCommissionState::Accepted;
}

bool ULakesideCommissionSubsystem::IsDelivered() const
{
	return GetState() == ELakesideCommissionState::Delivered;
}

bool ULakesideCommissionSubsystem::IsAcceptedOrDelivered() const
{
	return GetState() != ELakesideCommissionState::NotAccepted;
}

int32 ULakesideCommissionSubsystem::GetLastBasePayout() const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetLastBasePayout() : 0;
}

int32 ULakesideCommissionSubsystem::GetLastBonusPayout() const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetLastBonusPayout() : 0;
}

bool ULakesideCommissionSubsystem::AcceptCommission()
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub || Sub->GetCommissionState() != ELakesideCommissionState::NotAccepted)
	{
		return false;
	}
	const FLakesideSaveSnapshot Snapshot = Sub->CaptureSaveSnapshot();
	Sub->SetCommissionState(ELakesideCommissionState::Accepted, 0, 0, false);
	if (!Sub->SaveToDisk())
	{
		Sub->RestoreSaveSnapshot(Snapshot);
		UE_LOG(LogLakeside, Warning, TEXT("Commission: shed accept save failed, rolled back"));
		return false;
	}
	OnCommissionStateChanged.Broadcast(ELakesideCommissionState::Accepted);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayCommissionAccept();
		}
	}
	UE_LOG(LogLakeside, Log, TEXT("Commission: accepted Lao Gu shed job"));
	return true;
}

bool ULakesideCommissionSubsystem::DeliverCommission()
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	ULakesideWalletSubsystem* Wallet = ResolveWalletSubsystem();
	ULakesideRenovationSubsystem* Reno = ResolveRenovationSubsystem();
	if (!Sub || !Wallet || !Reno)
	{
		return false;
	}
	// Exactly one payout: only the Accepted state can transition to Delivered.
	if (Sub->GetCommissionState() != ELakesideCommissionState::Accepted)
	{
		return false;
	}
	if (!Reno->AreShedErrandsDone())
	{
		return false;
	}

	const int32 Bonus = Reno->AreHomeErrandsDone() ? BonusReward : 0;
	const int32 Total = BaseReward + Bonus;

	// Pay, upgrade, light the beacon and flip the state in memory first, then
	// persist with a single atomic save. A crash can therefore never land the
	// payout without the Delivered state (no double payout on the next run).
	const FLakesideSaveSnapshot Snapshot = Sub->CaptureSaveSnapshot();
	const int32 NewBalance = Snapshot.Balance + Total;
	Sub->SetBalance(NewBalance, false);
	Sub->SetToolLevel(2, false);
	Sub->SetBeaconLit(true, false);
	Sub->SetCommissionState(ELakesideCommissionState::Delivered, BaseReward, Bonus, false);
	if (!Sub->SaveToDisk())
	{
		// Disk write failed: roll the whole payload back and stay silent.
		Sub->RestoreSaveSnapshot(Snapshot);
		UE_LOG(LogLakeside, Warning, TEXT("Commission: shed delivery save failed, rolled back"));
		return false;
	}
	Wallet->OnBalanceChanged.Broadcast(NewBalance);
	Sub->ApplyBeaconState();
	OnCommissionStateChanged.Broadcast(ELakesideCommissionState::Delivered);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			APawn* P = World->GetFirstPlayerController() ? World->GetFirstPlayerController()->GetPawn() : nullptr;
			Audio->PlayPayoutCoins(P ? P->GetActorLocation() : FVector::ZeroVector);
		}
	}

	if (Reno)
	{
		Reno->EmitToast(FText::Format(FText::FromString(TEXT("老顾付了 ¥{0}")), FText::AsNumber(Total)), 5.0f);
	}
	UE_LOG(LogLakeside, Log, TEXT("Commission: delivered, paid ¥%d (bonus ¥%d), beacon lit"), Total, Bonus);
	return true;
}

ELakesideCommissionState ULakesideCommissionSubsystem::GetCommissionStateById(FName CommissionId) const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetCommissionStateById(CommissionId) : ELakesideCommissionState::NotAccepted;
}

int32 ULakesideCommissionSubsystem::GetLastBasePayoutById(FName CommissionId) const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetCommissionLastBasePayoutById(CommissionId) : 0;
}

int32 ULakesideCommissionSubsystem::GetLastBonusPayoutById(FName CommissionId) const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetCommissionLastBonusPayoutById(CommissionId) : 0;
}

bool ULakesideCommissionSubsystem::AcceptCommissionById(FName CommissionId)
{
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return AcceptCommission();
	}
	const bool bIsPier = CommissionId == TEXT("pier_lighting");
	const bool bIsLakeHouse2 = CommissionId == TEXT("lakehouse2_warm_lights");
	const bool bIsWestStudio = CommissionId == TEXT("west_studio_warm_lights");
	if (!bIsPier && !bIsLakeHouse2 && !bIsWestStudio)
	{
		return false;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub)
	{
		return false;
	}
	// The pier job only opens after the shed job; the LakeHouse2 job only
	// opens after the pier job has been handed in; the WestStudio job only
	// opens after the LakeHouse2 job has been handed in.
	const FName GateId = bIsWestStudio ? TEXT("lakehouse2_warm_lights") : bIsLakeHouse2 ? TEXT("pier_lighting") : TEXT("shed_cleanup");
	if (Sub->GetCommissionStateById(GateId) != ELakesideCommissionState::Delivered)
	{
		return false;
	}
	if (Sub->GetCommissionStateById(CommissionId) != ELakesideCommissionState::NotAccepted)
	{
		return false;
	}
	const FLakesideSaveSnapshot Snapshot = Sub->CaptureSaveSnapshot();
	Sub->SetCommissionRecordById(CommissionId, ELakesideCommissionState::Accepted, 0, 0, false);
	if (!Sub->SaveToDisk())
	{
		Sub->RestoreSaveSnapshot(Snapshot);
		UE_LOG(LogLakeside, Warning, TEXT("Commission: %s accept save failed, rolled back"), *CommissionId.ToString());
		return false;
	}
	OnCommissionByIdChanged.Broadcast(CommissionId, ELakesideCommissionState::Accepted);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayCommissionAccept();
		}
	}
	UE_LOG(LogLakeside, Log, TEXT("Commission: accepted %s job"), *CommissionId.ToString());
	return true;
}

bool ULakesideCommissionSubsystem::DeliverCommissionById(FName CommissionId)
{
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return DeliverCommission();
	}
	const bool bIsPier = CommissionId == TEXT("pier_lighting");
	const bool bIsLakeHouse2 = CommissionId == TEXT("lakehouse2_warm_lights");
	const bool bIsWestStudio = CommissionId == TEXT("west_studio_warm_lights");
	if (!bIsPier && !bIsLakeHouse2 && !bIsWestStudio)
	{
		return false;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	ULakesideWalletSubsystem* Wallet = ResolveWalletSubsystem();
	ULakesideRenovationSubsystem* Reno = ResolveRenovationSubsystem();
	if (!Sub || !Wallet || !Reno)
	{
		return false;
	}
	// Exactly one payout: only the Accepted state can transition to Delivered.
	if (Sub->GetCommissionStateById(CommissionId) != ELakesideCommissionState::Accepted)
	{
		return false;
	}
	if (bIsPier && !Reno->ArePierLampsRepaired())
	{
		return false;
	}
	if (bIsLakeHouse2 && !Reno->AreLakeHouse2TargetsDone())
	{
		return false;
	}
	if (bIsWestStudio && !Reno->AreWestStudioTargetsDone())
	{
		return false;
	}

	// Pay, mark the lights lit and flip the state in memory first, then
	// persist with a single atomic save so a crash can never double-pay.
	const int32 Reward = bIsWestStudio ? WestStudioReward : bIsLakeHouse2 ? LakeHouse2Reward : PierLightingReward;
	const FLakesideSaveSnapshot Snapshot = Sub->CaptureSaveSnapshot();
	const int32 NewBalance = Snapshot.Balance + Reward;
	Sub->SetBalance(NewBalance, false);
	if (bIsWestStudio)
	{
		Sub->SetWestStudioLit(true, false);
	}
	else if (bIsLakeHouse2)
	{
		Sub->SetLakeHouse2Lit(true, false);
	}
	else
	{
		Sub->SetPierLit(true, false);
	}
	Sub->SetCommissionRecordById(CommissionId, ELakesideCommissionState::Delivered, Reward, 0, false);
	if (!Sub->SaveToDisk())
	{
		// Disk write failed: roll the whole payload back, lights included.
		Sub->RestoreSaveSnapshot(Snapshot);
		UE_LOG(LogLakeside, Warning, TEXT("Commission: %s delivery save failed, rolled back"), *CommissionId.ToString());
		return false;
	}
	Wallet->OnBalanceChanged.Broadcast(NewBalance);
	if (bIsWestStudio)
	{
		Sub->ApplyWestStudioLightingState();
	}
	else if (bIsLakeHouse2)
	{
		Sub->ApplyLakeHouse2LightingState();
	}
	else
	{
		Sub->ApplyPierLightingState();
	}
	OnCommissionByIdChanged.Broadcast(CommissionId, ELakesideCommissionState::Delivered);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			APawn* P = World->GetFirstPlayerController() ? World->GetFirstPlayerController()->GetPawn() : nullptr;
			Audio->PlayPayoutCoins(P ? P->GetActorLocation() : FVector::ZeroVector);
		}
	}
	Reno->EmitToast(FText::Format(FText::FromString(TEXT("老顾付了 ¥{0}")), FText::AsNumber(Reward)), 5.0f);
	UE_LOG(LogLakeside, Log, TEXT("Commission: %s delivered, paid ¥%d"), *CommissionId.ToString(), Reward);
	return true;
}

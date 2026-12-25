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
	Sub->SetCommissionState(ELakesideCommissionState::Accepted, 0, 0, true);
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
	const int32 OldBalance = Wallet->GetBalance();
	const int32 OldToolLevel = Sub->GetToolLevel();
	const bool bOldBeaconLit = Sub->IsBeaconLit();
	const int32 OldBasePayout = Sub->GetLastBasePayout();
	const int32 OldBonusPayout = Sub->GetLastBonusPayout();
	const int32 NewBalance = OldBalance + Total;
	Sub->SetBalance(NewBalance, false);
	Sub->SetToolLevel(2, false);
	Sub->SetBeaconLit(true, false);
	Sub->SetCommissionState(ELakesideCommissionState::Delivered, BaseReward, Bonus, false);
	if (!Sub->SaveToDisk())
	{
		// Disk write failed: roll every in-memory change back and stay silent.
		Sub->SetBalance(OldBalance, false);
		Sub->SetToolLevel(OldToolLevel, false);
		Sub->SetBeaconLit(bOldBeaconLit, false);
		Sub->SetCommissionState(ELakesideCommissionState::Accepted, OldBasePayout, OldBonusPayout, false);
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
	if (CommissionId != TEXT("pier_lighting"))
	{
		return false;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub)
	{
		return false;
	}
	// The pier job only opens after the shed job has been handed in.
	if (Sub->GetCommissionState() != ELakesideCommissionState::Delivered)
	{
		return false;
	}
	if (Sub->GetCommissionStateById(CommissionId) != ELakesideCommissionState::NotAccepted)
	{
		return false;
	}
	Sub->SetCommissionRecordById(CommissionId, ELakesideCommissionState::Accepted, 0, 0, true);
	OnCommissionByIdChanged.Broadcast(CommissionId, ELakesideCommissionState::Accepted);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayCommissionAccept();
		}
	}
	UE_LOG(LogLakeside, Log, TEXT("Commission: accepted pier lighting job"));
	return true;
}

bool ULakesideCommissionSubsystem::DeliverCommissionById(FName CommissionId)
{
	if (CommissionId == TEXT("shed_cleanup"))
	{
		return DeliverCommission();
	}
	if (CommissionId != TEXT("pier_lighting"))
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
	if (!Reno->ArePierLampsRepaired())
	{
		return false;
	}

	// Pay, mark the pier lit and flip the state in memory first, then persist
	// with a single atomic save so a crash can never double-pay.
	const int32 OldBalance = Wallet->GetBalance();
	const bool bOldPierLit = Sub->IsPierLit();
	const int32 OldBasePayout = Sub->GetCommissionLastBasePayoutById(CommissionId);
	const int32 OldBonusPayout = Sub->GetCommissionLastBonusPayoutById(CommissionId);
	const int32 NewBalance = OldBalance + PierLightingReward;
	Sub->SetBalance(NewBalance, false);
	Sub->SetPierLit(true, false);
	Sub->SetCommissionRecordById(CommissionId, ELakesideCommissionState::Delivered, PierLightingReward, 0, false);
	if (!Sub->SaveToDisk())
	{
		// Disk write failed: roll every in-memory change back and stay silent.
		Sub->SetBalance(OldBalance, false);
		Sub->SetPierLit(bOldPierLit, false);
		Sub->SetCommissionRecordById(CommissionId, ELakesideCommissionState::Accepted, OldBasePayout, OldBonusPayout, false);
		UE_LOG(LogLakeside, Warning, TEXT("Commission: pier delivery save failed, rolled back"));
		return false;
	}
	Wallet->OnBalanceChanged.Broadcast(NewBalance);
	Sub->ApplyPierLightingState();
	OnCommissionByIdChanged.Broadcast(CommissionId, ELakesideCommissionState::Delivered);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			APawn* P = World->GetFirstPlayerController() ? World->GetFirstPlayerController()->GetPawn() : nullptr;
			Audio->PlayPayoutCoins(P ? P->GetActorLocation() : FVector::ZeroVector);
		}
	}
	Reno->EmitToast(FText::Format(FText::FromString(TEXT("老顾付了 ¥{0}")), FText::AsNumber(PierLightingReward)), 5.0f);
	UE_LOG(LogLakeside, Log, TEXT("Commission: pier lighting delivered, paid ¥%d, pier lit"), PierLightingReward);
	return true;
}

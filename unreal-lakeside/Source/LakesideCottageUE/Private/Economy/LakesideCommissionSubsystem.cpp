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
	const int32 NewBalance = Wallet->GetBalance() + Total;
	Sub->SetBalance(NewBalance, false);
	Sub->SetToolLevel(2, false);
	Sub->SetBeaconLit(true, false);
	Sub->SetCommissionState(ELakesideCommissionState::Delivered, BaseReward, Bonus, false);
	Sub->SaveToDisk();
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

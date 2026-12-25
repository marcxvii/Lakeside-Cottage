#include "Economy/LakesideWalletSubsystem.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Engine/World.h"

void ULakesideWalletSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	Collection.InitializeDependency<ULakesideSaveGameSubsystem>();
}

ULakesideSaveGameSubsystem* ULakesideWalletSubsystem::ResolveSaveSubsystem() const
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

int32 ULakesideWalletSubsystem::GetBalance() const
{
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	return Sub ? Sub->GetBalance() : 160;
}

bool ULakesideWalletSubsystem::CanAfford(int32 Amount) const
{
	return Amount <= 0 || GetBalance() >= Amount;
}

bool ULakesideWalletSubsystem::Spend(int32 Amount)
{
	return TrySpend(Amount);
}

void ULakesideWalletSubsystem::Earn(int32 Amount)
{
	TryEarn(Amount);
}

bool ULakesideWalletSubsystem::TrySpend(int32 Amount)
{
	if (Amount <= 0)
	{
		return true;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub || !CanAfford(Amount))
	{
		return false;
	}
	const int32 OldBalance = Sub->GetBalance();
	const int32 NewBalance = OldBalance - Amount;
	Sub->SetBalance(NewBalance, false);
	if (!Sub->SaveToDisk())
	{
		Sub->SetBalance(OldBalance, false);
		return false;
	}
	OnBalanceChanged.Broadcast(NewBalance);
	return true;
}

bool ULakesideWalletSubsystem::TryEarn(int32 Amount)
{
	if (Amount <= 0)
	{
		// Still broadcast so listeners can refresh with the current balance.
		OnBalanceChanged.Broadcast(GetBalance());
		return true;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub)
	{
		return false;
	}
	const int32 OldBalance = Sub->GetBalance();
	const int32 NewBalance = OldBalance + Amount;
	Sub->SetBalance(NewBalance, false);
	if (!Sub->SaveToDisk())
	{
		Sub->SetBalance(OldBalance, false);
		return false;
	}
	OnBalanceChanged.Broadcast(NewBalance);
	return true;
}

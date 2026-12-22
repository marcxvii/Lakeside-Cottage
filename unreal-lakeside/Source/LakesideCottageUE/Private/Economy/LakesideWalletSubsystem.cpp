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
	if (Amount <= 0)
	{
		return true;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub || !CanAfford(Amount))
	{
		return false;
	}
	const int32 NewBalance = Sub->GetBalance() - Amount;
	Sub->SetBalance(NewBalance, true);
	OnBalanceChanged.Broadcast(NewBalance);
	return true;
}

void ULakesideWalletSubsystem::Earn(int32 Amount)
{
	if (Amount <= 0)
	{
		// Still broadcast so listeners can refresh with the current balance.
		OnBalanceChanged.Broadcast(GetBalance());
		return;
	}
	ULakesideSaveGameSubsystem* Sub = ResolveSaveSubsystem();
	if (!Sub)
	{
		return;
	}
	const int32 NewBalance = Sub->GetBalance() + Amount;
	Sub->SetBalance(NewBalance, true);
	OnBalanceChanged.Broadcast(NewBalance);
}

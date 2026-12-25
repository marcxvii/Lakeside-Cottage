#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideWalletSubsystem.generated.h"

class ULakesideSaveGameSubsystem;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLakesideBalanceChanged, int32, NewBalance);

/**
 * Single-currency wallet (¥). The save payload stays the source of truth;
 * every spend or earn is persisted immediately through the save subsystem.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideWalletSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Wallet")
	int32 GetBalance() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Wallet")
	bool CanAfford(int32 Amount) const;

	/** Returns false without charging when the balance is too low. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Wallet")
	bool Spend(int32 Amount);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Wallet")
	void Earn(int32 Amount);

	/** Spend that only commits when the save write succeeds. On failure the
	 *  balance is rolled back and no balance event is broadcast. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Wallet")
	bool TrySpend(int32 Amount);

	/** Earn counterpart of TrySpend: false and fully rolled back when the
	 *  save write fails, so money on screen never disagrees with disk. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Wallet")
	bool TryEarn(int32 Amount);

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Wallet")
	FOnLakesideBalanceChanged OnBalanceChanged;

private:
	ULakesideSaveGameSubsystem* ResolveSaveSubsystem() const;

	mutable TWeakObjectPtr<ULakesideSaveGameSubsystem> BoundSaveSubsystem;
};

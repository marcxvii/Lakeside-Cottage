#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideCommissionSubsystem.generated.h"

class ULakesideRenovationSubsystem;
class ULakesideSaveGameSubsystem;
class ULakesideWalletSubsystem;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLakesideCommissionStateChanged, ELakesideCommissionState, NewState);

/**
 * Lao Gu's first shed commission: accept at the study computer, tidy the shed,
 * then hand it back at the same computer. Paying happens exactly once and is
 * persisted. The ¥300 bonus needs the home chores finished before handing in.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideCommissionSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	static constexpr int32 BaseReward = 1200;
	static constexpr int32 BonusReward = 300;

	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	ELakesideCommissionState GetState() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	bool IsAccepted() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	bool IsDelivered() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	bool IsAcceptedOrDelivered() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBasePayout() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBonusPayout() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Commission")
	bool AcceptCommission();

	/** Pays base reward (plus bonus when home is tidy too), upgrades tools to tier 2 and lights the beacon. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Commission")
	bool DeliverCommission();

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Commission")
	FOnLakesideCommissionStateChanged OnCommissionStateChanged;

private:
	ULakesideSaveGameSubsystem* ResolveSaveSubsystem() const;
	ULakesideWalletSubsystem* ResolveWalletSubsystem() const;
	ULakesideRenovationSubsystem* ResolveRenovationSubsystem() const;

	mutable TWeakObjectPtr<ULakesideSaveGameSubsystem> BoundSaveSubsystem;
	mutable TWeakObjectPtr<ULakesideWalletSubsystem> BoundWalletSubsystem;
	mutable TWeakObjectPtr<ULakesideRenovationSubsystem> BoundRenovationSubsystem;
};

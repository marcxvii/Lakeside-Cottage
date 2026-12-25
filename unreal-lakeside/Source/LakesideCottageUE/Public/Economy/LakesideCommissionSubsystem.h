#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideCommissionSubsystem.generated.h"

class ULakesideRenovationSubsystem;
class ULakesideSaveGameSubsystem;
class ULakesideWalletSubsystem;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLakesideCommissionStateChanged, ELakesideCommissionState, NewState);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnLakesideCommissionByIdChanged, FName, CommissionId, ELakesideCommissionState, NewState);

/**
 * Lao Gu's commissions: the first shed job (accept at the study computer,
 * tidy the shed, hand it back there; the ¥300 bonus needs the home chores
 * finished first) and the second pier lighting job, which only opens once
 * the shed job is delivered. Paying happens exactly once and is persisted.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideCommissionSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	static constexpr int32 BaseReward = 1200;
	static constexpr int32 BonusReward = 300;
	static constexpr int32 PierLightingReward = 650;
	static constexpr const TCHAR* ShedCleanupId = TEXT("shed_cleanup");
	static constexpr const TCHAR* PierLightingId = TEXT("pier_lighting");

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

	/** Multi-commission entry points (Wave 1). shed_cleanup delegates to the
	 *  parameterless pair above; pier_lighting gates on the shed delivery. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	ELakesideCommissionState GetCommissionStateById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBasePayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBonusPayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Commission")
	bool AcceptCommissionById(FName CommissionId);

	/** Pier delivery pays ¥650 once, flips bPierLit and burns the pier lamps
	 *  steady in the same single atomic save. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Commission")
	bool DeliverCommissionById(FName CommissionId);

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Commission")
	FOnLakesideCommissionStateChanged OnCommissionStateChanged;

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Commission")
	FOnLakesideCommissionByIdChanged OnCommissionByIdChanged;

private:
	ULakesideSaveGameSubsystem* ResolveSaveSubsystem() const;
	ULakesideWalletSubsystem* ResolveWalletSubsystem() const;
	ULakesideRenovationSubsystem* ResolveRenovationSubsystem() const;

	mutable TWeakObjectPtr<ULakesideSaveGameSubsystem> BoundSaveSubsystem;
	mutable TWeakObjectPtr<ULakesideWalletSubsystem> BoundWalletSubsystem;
	mutable TWeakObjectPtr<ULakesideRenovationSubsystem> BoundRenovationSubsystem;
};

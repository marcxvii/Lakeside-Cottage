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
 * finished first), the second pier lighting job, which only opens once
 * the shed job is delivered, the third LakeHouse2 warm lights job,
 * which only opens once the pier job is delivered, and the fourth
 * WestStudio warm lights job, which only opens once the LakeHouse2 job
 * is delivered. Paying happens exactly once and is persisted.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideCommissionSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	static constexpr int32 BaseReward = 1200;
	static constexpr int32 BonusReward = 300;
	static constexpr int32 PierLightingReward = 650;
	// Third job: 160 start + 1200 first + 300 bonus + 650 pier + 980 here
	// = 3290 total income. The full 15 piece catalog costs far more than
	// that, so the player still has to choose instead of buying everything.
	static constexpr int32 LakeHouse2Reward = 980;
	// Fourth job: 3290 total income so far + 1150 here = 4440.
	static constexpr int32 WestStudioReward = 1150;
	static constexpr const TCHAR* ShedCleanupId = TEXT("shed_cleanup");
	static constexpr const TCHAR* PierLightingId = TEXT("pier_lighting");
	static constexpr const TCHAR* LakeHouse2Id = TEXT("lakehouse2_warm_lights");
	static constexpr const TCHAR* WestStudioId = TEXT("west_studio_warm_lights");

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
	 *  parameterless pair above; pier_lighting gates on the shed delivery,
	 *  lakehouse2_warm_lights gates on the pier delivery, and
	 *  west_studio_warm_lights gates on the LakeHouse2 delivery. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	ELakesideCommissionState GetCommissionStateById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBasePayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Commission")
	int32 GetLastBonusPayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Commission")
	bool AcceptCommissionById(FName CommissionId);

	/** Pier delivery pays ¥650 once, flips bPierLit and burns the pier lamps
	 *  steady in the same single atomic save. LakeHouse2 delivery pays ¥980
	 *  once, flips bLakeHouse2Lit and warms the house lights the same way.
	 *  WestStudio delivery pays ¥1150 once, flips bWestStudioLit and warms
	 *  the studio lights the same way. */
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

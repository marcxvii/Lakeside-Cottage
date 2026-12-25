#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideSaveGameSubsystem.generated.h"

/**
 * Owns the single ULakesideSaveGame payload and persists it atomically:
 * the slot is written to a temp file first, then moved over the final file,
 * so a crash mid-write can never corrupt the last good save.
 * A different slot can be selected with -LakesideSave=<name> (used by QA runs).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideSaveGameSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void OnWorldBeginPlay(UWorld& InWorld) override;

	/** True only when this world's initial load restored a valid save. */
	bool HasLoadedSave() const { return bLoadedSave; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool SaveToDisk();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool LoadFromDisk();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void ResetSaveData();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetBalance() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetBalance(int32 NewBalance, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetToolLevel() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetToolLevel(int32 NewLevel, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	ELakesideCommissionState GetCommissionState() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetCommissionState(ELakesideCommissionState NewState, int32 BasePayout = 0, int32 BonusPayout = 0, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	bool IsBeaconLit() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetBeaconLit(bool bLit, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetLastBasePayout() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetLastBonusPayout() const;

	/** Per-commission ledger access (Wave 1 multi-commission). shed_cleanup
	 *  keeps answering from the flat mirror fields so old saves stay exact. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	ELakesideCommissionState GetCommissionStateById(FName CommissionId) const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetCommissionRecordById(FName CommissionId, ELakesideCommissionState NewState, int32 BasePayout = 0, int32 BonusPayout = 0, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetCommissionLastBasePayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetCommissionLastBonusPayoutById(FName CommissionId) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	bool IsPierLit() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetPierLit(bool bLit, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	const TArray<FLakesideSavedFurniture>& GetFurnitureRecords() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SyncFurnitureRecords(const TArray<FLakesideSavedFurniture>& Records);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	const TArray<FName>& GetCompletedTargets() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetCompletedTargets(const TArray<FName>& Targets, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	const TArray<FLakesideSavedWallPaint>& GetWallPaintRecords() const;

	const FLakesideSavedWallPaint* FindWallPaintRecord(FName WallId) const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SyncWallPaintRecords(const TArray<FLakesideSavedWallPaint>& Records, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	int32 GetSelectedPaintIndex() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetSelectedPaintIndex(int32 NewIndex, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	float GetBrightnessOffsetEV() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetBrightnessOffsetEV(float OffsetEV, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	float GetContrastScale() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetContrastScale(float Scale, bool bSave = true);

	/** Turns the far-shore shed lamp and window glow on or off. Returns true when both actors were found. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool ApplyBeaconState();

	/** Burns the three pier lamps (PierLamp_Light_N world point lights plus the
	 *  PierLamp_Glow_N emissive caps) steady when the pier job is delivered.
	 *  Returns true when at least one lamp light was found. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool ApplyPierLightingState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	FString GetSlotName() const { return SlotName; }

private:
	void EnsureData();
	void QuarantineCorruptSave(const FString& FinalPath);
	FString GetFinalSavePath() const;
	FString GetTempSavePath() const;
	FString ResolveSlotName() const;
	void RetryApplyBeacon();

	UPROPERTY()
	TObjectPtr<ULakesideSaveGame> SaveData;

	FString SlotName = TEXT("LakesideSave01");
	bool bLoadedSave = false;

	FTimerHandle BeaconRetryTimer;
	int32 BeaconRetryCount = 0;
};

#pragma once

#include "CoreMinimal.h"
#include "Core/LakesideSaveGame.h"
#include "Subsystems/WorldSubsystem.h"
#include "LakesideSaveGameSubsystem.generated.h"

/** In-memory copy of the whole save payload, used to roll a failed
 *  SaveToDisk transaction back to the exact pre-change state. */
struct FLakesideSaveSnapshot
{
	int32 Balance = 160;
	int32 ToolLevel = 1;
	ELakesideCommissionState CommissionState = ELakesideCommissionState::NotAccepted;
	bool bBeaconLit = false;
	int32 LastBasePayout = 0;
	int32 LastBonusPayout = 0;
	TArray<FLakesideSavedFurniture> Furniture;
	TArray<FName> CompletedTargets;
	TArray<FLakesideSavedWallPaint> PaintedWalls;
	int32 SelectedPaintIndex = 0;
	float BrightnessOffsetEV = 0.0f;
	float ContrastScale = 1.04f;
	TArray<FLakesideCommissionRecord> CommissionRecords;
	bool bPierLit = false;
	bool bLakeHouse2Lit = false;
	bool bWestStudioLit = false;
};

/**
 * Owns the single ULakesideSaveGame payload and persists it atomically:
 * the slot is written to a temp file first, then moved over the final file,
 * so a crash mid-write can never corrupt the last good save.
 * A different slot can be selected with -LakesideSave=<name> (used by QA runs).
 */
/** Read-only summary of one slot file on disk, for the Lakeside OS save page.
 *  Building a summary never mutates the live SaveData payload. */
USTRUCT(BlueprintType)
struct LAKESIDECOTTAGEUE_API FLakesideSaveSlotSummary
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	FString SlotName;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	FString DisplayName;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	int32 Balance = 160;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	int32 DeliveredCommissionCount = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	FString LastSavedText;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	bool bIsCurrent = false;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	bool bIsCorrupt = false;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Save")
	int64 FileSizeBytes = 0;
};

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
	bool IsLakeHouse2Lit() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetLakeHouse2Lit(bool bLit, bool bSave = true);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	bool IsWestStudioLit() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SetWestStudioLit(bool bLit, bool bSave = true);

	/** Copies the live payload so a caller can undo a whole transaction. */
	FLakesideSaveSnapshot CaptureSaveSnapshot() const;

	/** Restores a captured payload in memory only. The disk file keeps the
	 *  last successfully written state, matching the restored memory. */
	void RestoreSaveSnapshot(const FLakesideSaveSnapshot& Snapshot);

	/** QA-only switch: when on, SaveToDisk reports failure without writing.
	 *  Guarded in the implementation: only honored under -AgentMode with the
	 *  DisplayTrial slot, so real play can never trip it. */
	void SetForceSaveFailureForTest(bool bForce);
	bool IsForceSaveFailureForTest() const { return bForceSaveFailureForTest; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	const TArray<FLakesideSavedFurniture>& GetFurnitureRecords() const;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	void SyncFurnitureRecords(const TArray<FLakesideSavedFurniture>& Records);

	/** Sets the furniture records in memory and persists them in one write.
	 *  Returns the SaveToDisk result so callers can roll back on failure. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool TrySyncFurnitureRecords(const TArray<FLakesideSavedFurniture>& Records);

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

	/** Third commission delivered: LakeHouse2 lights burn at full warm level,
	 *  otherwise only the faint watch glow from the contract table.
	 *  Returns true when at least one LakeHouse2 light actor was found. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool ApplyLakeHouse2LightingState();

	/** Fourth commission delivered: WestStudio lights burn at full warm level,
	 *  otherwise only the faint watch glow from the contract table (the guard
	 *  light stays on either way).
	 *  Returns true when at least one WestStudio light actor was found. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool ApplyWestStudioLightingState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Save")
	FString GetSlotName() const { return SlotName; }

	/** Summaries of every player slot on disk. The DisplayTrial QA slot is
	 *  hidden unless it is the slot currently in use, so it can never be
	 *  deleted from the player UI by accident. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	TArray<FLakesideSaveSlotSummary> ListSaveSlots() const;

	/** Saves the current slot, loads the target slot and reloads the whole
	 *  level, so furniture, stains, lights and spawn state can never leak
	 *  across slots. Aborts (and restores the old slot) on any failure. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool SwitchToSaveSlot(const FString& TargetSlotName);

	/** Saves the current slot, then enters a brand new clean slot (auto-named
	 *  LakesideSave02, LakesideSave03 and so on when no name is given) and
	 *  reloads the level into the fresh opening. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool CreateNewSaveSlot(const FString& DesiredSlotName = TEXT(""));

	/** Deletes a non-current, non-test slot file. The current slot and the
	 *  DisplayTrial QA slot are always refused. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Save")
	bool DeleteSaveSlot(const FString& TargetSlotName);

private:
	void EnsureData();
	void QuarantineCorruptSave(const FString& FinalPath);
	FString GetFinalSavePath() const;
	FString GetTempSavePath() const;
	FString GetFinalSavePathFor(const FString& InSlotName) const;
	FString GetPointerSavePath() const;
	FString ResolveSlotName() const;
	void RememberActiveSlot(const FString& InSlotName) const;
	bool OpenMainLevel();
	void RetryApplyBeacon();

	UPROPERTY()
	TObjectPtr<ULakesideSaveGame> SaveData;

	FString SlotName = TEXT("LakesideSave01");
	bool bLoadedSave = false;

	FTimerHandle BeaconRetryTimer;
	int32 BeaconRetryCount = 0;
	bool bForceSaveFailureForTest = false;
};

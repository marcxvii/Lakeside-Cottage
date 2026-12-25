#pragma once

#include "CoreMinimal.h"
#include "Renovation/LakesideRenovationTypes.h"
#include "Subsystems/WorldSubsystem.h"
#include "TimerManager.h"
#include "LakesideRenovationSubsystem.generated.h"

class ALakesideCarryItemActor;
class ALakesideDirtActor;
class ALakesideInstallSlotActor;
class ALakesidePaintWallActor;
class ALakesideRepairSpotActor;
class ALakesideTrashActor;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnRenovationStatsChanged, const FLakesideRenovationStats&, Stats);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnRenovationToast, FText, Message, float, DurationSeconds);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnFurnitureRefunded, FText, ItemName, int32, RefundAmount);

/**
 * Coordinates M2 renovation targets (trash, dirt decals, repair spots, paintable walls,
 * heavy carry items, and placed furniture counts), enforcing >=90% dirt chain-clear and
 * <=5 remaining gentle guidance.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideRenovationSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RefreshAndBroadcastStats();

	struct FErrand
	{
		FString Action;
		FString Hint;
		bool bDone;
		bool bShed;
		/** Wave 1 pier lamp repairs: tracked apart from both the shed job and
		 *  the home chores so neither gate waits on the pier lamps. */
		bool bPierLamp;
		/** Wave 3 LakeHouse2 targets: tracked apart from the shed job, the
		 *  home chores and the pier lamps so no earlier gate waits on them. */
		bool bLakeHouse2;
		/** Wave 4 WestStudio targets: tracked apart from every earlier job
		 *  so no earlier gate waits on them. */
		bool bWestStudio;
	};
	const TArray<FErrand>& GetErrands() const { return Errands; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FLakesideRenovationStats GetStats() const { return CachedStats; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RegisterTrash(ALakesideTrashActor* Actor);
	void UnregisterTrash(ALakesideTrashActor* Actor);
	void NotifyTrashCleared(ALakesideTrashActor* Actor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RegisterDirt(ALakesideDirtActor* Actor);
	void UnregisterDirt(ALakesideDirtActor* Actor);
	void NotifyDirtCleaned(ALakesideDirtActor* Actor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RegisterRepairSpot(ALakesideRepairSpotActor* Actor);
	void UnregisterRepairSpot(ALakesideRepairSpotActor* Actor);
	void NotifyRepairCompleted(ALakesideRepairSpotActor* Actor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RegisterPaintWall(ALakesidePaintWallActor* Actor);
	void UnregisterPaintWall(ALakesidePaintWallActor* Actor);
	void NotifyWallPainted(ALakesidePaintWallActor* Actor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RegisterCarrySlot(ALakesideInstallSlotActor* Actor);
	void UnregisterCarrySlot(ALakesideInstallSlotActor* Actor);
	void NotifyCarryInstalled(ALakesideInstallSlotActor* Actor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void NotifyFurniturePlaced(int32 NewPlacedCount);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void NotifyFurnitureRefunded(const FText& ItemName, int32 Amount);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void EmitToast(const FText& Message, float DurationSeconds = 3.2f);

	/** Lightweight procedural particle burst (wood chips, water droplets, dust) using basic meshes. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SpawnBurstParticles(const FVector& Origin, const FVector& Normal, const FLinearColor& Color, int32 Count = 8, float Speed = 180.0f, float ParticleSize = 3.2f, float OriginScatterRadius = 0.0f, float NormalWeight = 1.0f, float RandomWeight = 0.65f);

	/** Editor/automation helper: apply full clean/repaired/painted/installed state for before/after capture. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void CompleteAllForPreview();

	/** Editor/automation helper: reset all renovation targets back to before state. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetAllForPreview();

	static UMaterialInterface* LoadSolidMaterial();
	static UMaterialInterface* LoadDirtMaterial();
	static UMaterialInterface* LoadPreviewMaterial();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	const TArray<FLakesidePaintSwatch>& GetPaintSwatches() const { return PaintSwatches; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	const TArray<FLakesideFurnitureItem>& GetFurnitureCatalog() const { return FurnitureCatalog; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool AreShedErrandsDone() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool AreHomeErrandsDone() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetShedRemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetHomeRemainingCount() const;

	/** Wave 1 pier lamps (M3_Repair_PierLamp repair spots on the shed pier). */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool ArePierLampsRepaired() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetPierLampRemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetPierLampTotalCount() const;

	/** Wave 3 LakeHouse2 tidy-up: at least one M3_Repair_LakeHouse2 repair and
	 *  at least one M3_Dirt_LakeHouse2 clean, all of them finished. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool AreLakeHouse2TargetsDone() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetLakeHouse2RemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetLakeHouse2RepairRemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetLakeHouse2DirtRemainingCount() const;

	/** Wave 4 WestStudio tidy-up: at least one M3_Repair_WestStudio repair and
	 *  at least one M3_Dirt_WestStudio clean, all of them finished. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool AreWestStudioTargetsDone() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetWestStudioRemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetWestStudioRepairRemainingCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetWestStudioDirtRemainingCount() const;

	/** Writes the labels of all completed renovation targets and per-wall paint states into the save payload. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void PersistCompletedTargets();

	/** Debounced paint persistence so holding the roller does not write disk every frame. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ScheduleWallPaintSave();

	/** Immediately flushes pending wall paint progress to disk (no-op when clean). */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void FlushWallPaintSave();

	bool IsPersistSuppressedForPreview() const { return bPersistSuppressedForPreview; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Renovation")
	FOnRenovationStatsChanged OnStatsChanged;

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Renovation")
	FOnRenovationToast OnToast;

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Renovation")
	FOnFurnitureRefunded OnFurnitureRefunded;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation", meta = (ClampMin = "0.5", ClampMax = "1.0"))
	float DirtAutoClearThreshold = 0.90f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation", meta = (ClampMin = "1", ClampMax = "10"))
	int32 DirtHintRemainingThreshold = 5;

private:
	void InitDefaults();
	void CheckDirtMilestones();
	void ApplySavedProgressTo(AActor* Actor);

	FTimerHandle WallPaintSaveTimer;
	bool bWallPaintDirty = false;

	TArray<TWeakObjectPtr<ALakesideTrashActor>> TrashActors;
	TArray<TWeakObjectPtr<ALakesideDirtActor>> DirtActors;
	TArray<TWeakObjectPtr<ALakesideRepairSpotActor>> RepairActors;
	TArray<TWeakObjectPtr<ALakesidePaintWallActor>> PaintWallActors;
	TArray<TWeakObjectPtr<ALakesideInstallSlotActor>> CarrySlotActors;

	TArray<FLakesidePaintSwatch> PaintSwatches;
	TArray<FLakesideFurnitureItem> FurnitureCatalog;

	FLakesideRenovationStats CachedStats;
	TArray<FErrand> Errands;
	bool bDirtChainClearTriggered = false;
	bool bDirtHintTriggered = false;
	/** Preview helpers must never write progress into the real save slot. */
	bool bPersistSuppressedForPreview = false;
};

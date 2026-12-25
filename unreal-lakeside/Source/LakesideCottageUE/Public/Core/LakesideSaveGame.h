#pragma once

#include "CoreMinimal.h"
#include "GameFramework/SaveGame.h"
#include "LakesideSaveGame.generated.h"

UENUM(BlueprintType)
enum class ELakesideCommissionState : uint8
{
	NotAccepted UMETA(DisplayName = "NotAccepted"),
	Accepted UMETA(DisplayName = "Accepted"),
	Delivered UMETA(DisplayName = "Delivered")
};

/** One commission ledger entry. Appended at the end of the save payload so
 *  pre-existing saves (which lack the field) keep their default state. */
USTRUCT(BlueprintType)
struct FLakesideCommissionRecord
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	FName Id = NAME_None;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	ELakesideCommissionState State = ELakesideCommissionState::NotAccepted;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 LastBasePayout = 0;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 LastBonusPayout = 0;
};

USTRUCT(BlueprintType)
struct FLakesideSavedFurniture
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	FName Id = NAME_None;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 PaidPrice = 0;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	FVector Location = FVector::ZeroVector;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	FRotator Rotation = FRotator::ZeroRotator;
};

USTRUCT(BlueprintType)
struct FLakesideSavedWallPaint
{
	GENERATED_BODY()

	/** Same key as CompletedTargets (Actor->GetActorNameOrLabel()). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	FName WallId = NAME_None;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<float> StripProgress;

	/** True once a strip has received one full coat; recoloring keeps it painted. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<bool> StripCovered;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FLinearColor> StripBaseColors;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FLinearColor> StripTargetColors;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<float> WeatheringRemaining;
};

/**
 * Single atomic save payload for M3: wallet balance, Lao Gu commission state,
 * placed furniture (with paid prices), tool tier, renovation target progress
 * and the Horizon Beacon lamp on the far shore shed.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ULakesideSaveGame : public USaveGame
{
	GENERATED_BODY()

public:
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 Balance = 160;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 ToolLevel = 1;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	ELakesideCommissionState CommissionState = ELakesideCommissionState::NotAccepted;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	bool bBeaconLit = false;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 LastBasePayout = 0;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 LastBonusPayout = 0;

	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FLakesideSavedFurniture> Furniture;

	/** Actor labels of renovation targets already completed (trash, dirt, repair, paint, carry). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FName> CompletedTargets;

	/** Per-wall paint colors and partial coat progress for walls that have paint on them. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FLakesideSavedWallPaint> PaintedWalls;

	/** Paint swatch index currently selected on the roller. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	int32 SelectedPaintIndex = 0;

	/** Player display brightness offset in EV stops (applied over preset base bias). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	float BrightnessOffsetEV = 0.0f;

	/** Player display contrast multiplier (1.0 = neutral, 1.04 = calibrated default). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	float ContrastScale = 1.04f;

	/** Per-commission ledger (Wave 1). The flat fields above stay the
	 *  authoritative mirror for the first commission (shed_cleanup). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	TArray<FLakesideCommissionRecord> CommissionRecords;

	/** Second commission(pier_lighting) delivered: the three pier lamps burn steady. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	bool bPierLit = false;

	/** Third commission(lakehouse2_warm_lights) delivered: LakeHouse2 burns warm. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	bool bLakeHouse2Lit = false;

	/** Fourth commission(west_studio_warm_lights) delivered: WestStudio burns warm. */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	bool bWestStudioLit = false;
};

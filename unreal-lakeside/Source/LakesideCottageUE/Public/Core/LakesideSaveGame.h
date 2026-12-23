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

	/** Player display brightness offset in EV stops (applied over preset base bias). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	float BrightnessOffsetEV = 0.0f;

	/** Player display contrast multiplier (1.0 = neutral, 1.04 = calibrated default). */
	UPROPERTY(BlueprintReadWrite, Category = "Lakeside|Save")
	float ContrastScale = 1.04f;
};

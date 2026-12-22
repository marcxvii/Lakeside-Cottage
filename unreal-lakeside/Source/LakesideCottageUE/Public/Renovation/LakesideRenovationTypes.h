#pragma once

#include "CoreMinimal.h"
#include "LakesideRenovationTypes.generated.h"

UENUM(BlueprintType)
enum class ELakesideTool : uint8
{
	Hand UMETA(DisplayName = "Hand"),
	Mop UMETA(DisplayName = "Mop"),
	Hammer UMETA(DisplayName = "Hammer"),
	Roller UMETA(DisplayName = "Roller"),
	Furniture UMETA(DisplayName = "Furniture")
};

USTRUCT(BlueprintType)
struct FLakesidePaintSwatch
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FText Name;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FLinearColor Color = FLinearColor(0.89f, 0.86f, 0.80f, 1.0f);

	FLakesidePaintSwatch() = default;
	FLakesidePaintSwatch(const FText& InName, const FLinearColor& InColor)
		: Name(InName), Color(InColor)
	{
	}
};

USTRUCT(BlueprintType)
struct FLakesideFurnitureItem
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FName Id = NAME_None;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FText DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	int32 Price = 160;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FString MeshPath;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FVector Scale = FVector::OneVector;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FVector CollisionExtent = FVector(32.0f, 32.0f, 36.0f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	FLinearColor Tint = FLinearColor(0.82f, 0.72f, 0.58f, 1.0f);
};

USTRUCT(BlueprintType)
struct FLakesideRenovationStats
{
	GENERATED_BODY()

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 TrashCleared = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 TrashTotal = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 DirtCleaned = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 DirtTotal = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 RepairsDone = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 RepairsTotal = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 WallsPainted = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 WallsTotal = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 CarryInstalled = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 CarryTotal = 0;

	UPROPERTY(BlueprintReadOnly, Category = "Lakeside|Renovation")
	int32 FurniturePlaced = 0;

	bool HasAnyTargets() const
	{
		return (TrashTotal + DirtTotal + RepairsTotal + WallsTotal + CarryTotal) > 0;
	}

	int32 GetCompletedTasks() const
	{
		return TrashCleared + DirtCleaned + RepairsDone + WallsPainted + CarryInstalled;
	}

	int32 GetTotalTasks() const
	{
		return TrashTotal + DirtTotal + RepairsTotal + WallsTotal + CarryTotal;
	}
};

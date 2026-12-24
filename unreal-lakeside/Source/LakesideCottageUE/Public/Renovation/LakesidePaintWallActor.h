#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesidePaintWallActor.generated.h"

struct FLakesideSavedWallPaint;
class UMaterialInstanceDynamic;
class UMaterialInterface;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Paintable interior wall composed of seamless vertical roller strips.
 * Players hold LMB with the roller to coat strip-by-strip (C cycles paint color swatches).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesidePaintWallActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesidePaintWallActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	/** Paint the strip nearest to WorldHitPoint using TargetColor. Returns true when whole wall completes. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	bool PaintAtWorldPoint(const FVector& WorldHitPoint, const FLinearColor& TargetColor, float DeltaTime);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void PaintWholeWallInstant(const FLinearColor& TargetColor, bool bSilent = false);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetWallState();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void RebuildWallStrips() { BuildStrips(); }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsFullyPainted() const { return bFullyPainted; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetPaintedStripCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	int32 GetTotalStripCount() const { return StripCount; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	float GetStripProgress(int32 Index) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsStripCovered(int32 Index) const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FLinearColor GetStripVisualColor(int32 Index) const;

	FLakesideSavedWallPaint CapturePaintState(FName WallId) const;
	void RestorePaintState(const FLakesideSavedWallPaint& Record);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FVector WallDimensions = FVector(3.0f, 240.0f, 220.0f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation", meta = (ClampMin = "2", ClampMax = "12"))
	int32 StripCount = 6;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FLinearColor UnpaintedColor = FLinearColor(0.58f, 0.56f, 0.52f, 1.0f);

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

private:
	void BuildStrips();
	int32 FindNearestStripIndex(const FVector& WorldHitPoint) const;
	void UpdateStripVisual(int32 Index);
	UMaterialInterface* LoadWallPaintMaterial();

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInterface> WallPaintMaterial;
	bool bUsingFallbackMaterial = false;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UStaticMeshComponent>> StripMeshes;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UMaterialInstanceDynamic>> StripMIDs;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UStaticMeshComponent>> WeatheringMeshes;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UMaterialInstanceDynamic>> WeatheringMIDs;

	TArray<float> StripProgress;
	TArray<float> StripWetness;
	TArray<float> StripPaintWorldZ;
	TArray<float> WeatheringRemaining;
	TArray<FLinearColor> StripBaseColors;
	TArray<FLinearColor> StripTargetColors;
	TArray<bool> StripCovered;
	bool bFullyPainted = false;
};

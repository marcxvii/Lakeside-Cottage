#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideDirtActor.generated.h"

class UBoxComponent;
class UDecalComponent;
class UMaterialInstanceDynamic;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Cleanable stain/mud patch rendered with both a real projected Decal and an optional thin
 * matte fallback surface so it stays crisp across any floor/wall material in SM6 Lumen.
 * Supports hold-to-scrub dissolve, >=90% chain-clear, and gentle <=5 remaining pulse hint.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideDirtActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideDirtActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	/** Apply scrubbing work in seconds; returns true when this dirt patch finishes cleaning. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	bool Scrub(float DeltaTime, float ScrubSpeedMultiplier = 1.0f);

	/** Scrub anchored at a world-space hit point so particles hug the touched spot. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	bool ScrubAtWorldPoint(float DeltaTime, float ScrubSpeedMultiplier, const FVector& WorldHitPoint, const FVector& WorldHitNormal);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetCleanedInstant(bool bSilent = false);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetDirtState();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetHintActive(bool bActive);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsCleaned() const { return bIsCleaned; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	float GetCleanProgress() const { return CleanProgress; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool HasLastHitPoint() const { return bHasLastHitPoint; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FVector GetLastHitPoint() const { return LastHitPoint; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FVector GetLastHitNormal() const { return LastHitNormal; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FVector StainExtent = FVector(46.0f, 46.0f, 12.0f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FLinearColor StainColor = FLinearColor(0.24f, 0.17f, 0.11f, 1.0f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation", meta = (ClampMin = "0.2"))
	float ScrubDuration = 0.85f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	UMaterialInterface* CustomDecalMaterial = nullptr;

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UDecalComponent> DirtDecal;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> StainOverlay;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UBoxComponent> TraceBox;

private:
	bool ScrubInternal(float DeltaTime, float ScrubSpeedMultiplier, bool bHasHit, const FVector& WorldHitPoint, const FVector& WorldHitNormal);
	FVector ProjectHitToSurface(const FVector& WorldHitPoint) const;
	FVector GetSurfaceCenterWorld() const;
	void SpawnScrubParticles(const FVector& WorldPoint, const FVector& WorldNormal, int32 Count, float Speed, float ParticleSize, const FLinearColor& Color);
	void UpdateVisuals();

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> OverlayMID;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> DecalMID;

	bool bIsCleaned = false;
	bool bHintActive = false;
	float CleanProgress = 0.0f;
	float HintPhase = 0.0f;
	float LastParticleAccum = 0.0f;
	bool bHasLastHitPoint = false;
	FVector LastHitPoint = FVector::ZeroVector;
	FVector LastHitNormal = FVector::UpVector;
	FVector BaseOverlayScale = FVector(0.92f, 0.92f, 1.0f);
};

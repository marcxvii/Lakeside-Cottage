#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideLightActor.generated.h"

class ALight;
class UMaterialInstanceDynamic;
class UMaterialInterface;
class UPointLightComponent;
class USceneComponent;
class UStaticMeshComponent;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLightStateChanged, bool, bIsOn);

/**
 * Interactive warm light controller (wall switch or lamp) toggling its own light and/or linked level lights.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideLightActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideLightActor();

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	/** Animated toggle used by player interaction: fades from the current intensity over about 0.18s. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Light")
	void SetLightOn(bool bNewOn);

	/** Direct snap used by initial load / save restore so a scene never fades in from the wrong state. */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Light")
	void SetLightOnImmediate(bool bNewOn);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	bool IsLightOn() const { return bIsOn; }

	/** 0 when fully off, 1 when fully on, between those values while a fade is running. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	float GetCurrentIntensityFactor() const { return CurrentIntensityFactor; }

	/** Current rocker pitch in degrees: negative is the on position, positive is off. */
	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	float GetTogglePitchDegrees() const { return CurrentTogglePitch; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	bool IsTransitioning() const { return bLightTransitioning || bToggleTransitioning; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	UStaticMeshComponent* GetToggleMesh() const { return ToggleMesh; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Light")
	FOnLightStateChanged OnLightStateChanged;

	/** Existing level lights controlled by this switch (e.g. CABIN_Light_0..2 or PorchLight). */
	UPROPERTY(EditInstanceOnly, BlueprintReadWrite, Category = "Lakeside|Light")
	TArray<TObjectPtr<ALight>> ControlledLights;

	/** Optional emissive fixture/lantern actors whose visibility or tint reflects state. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Light")
	bool bUseOwnPointLight = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Light")
	bool bStartOn = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Light")
	float OwnLightIntensity = 45.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Light")
	FText TurnOnPromptText;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Light")
	FText TurnOffPromptText;

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> SwitchMesh;

	/** Visual-only rocker pivot on +X panel face; rotation is about local pitch (Y) axis. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> TogglePivot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> ToggleMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UPointLightComponent> OwnPointLight;

private:
	void EnsureCachedIntensities();
	void ApplyIntensityFactor(float Factor);
	void SnapToState(bool bNewOn);
	void UpdateToggleMaterial();

	static constexpr float ToggleOnPitch = -16.0f;
	static constexpr float ToggleOffPitch = 16.0f;
	static constexpr float LightFadeSeconds = 0.18f;
	static constexpr float ToggleFlipSeconds = 0.10f;

	bool bIsOn = true;
	TArray<float> CachedIntensities;

	float CurrentIntensityFactor = 1.0f;
	float CurrentTogglePitch = ToggleOnPitch;
	float FromIntensityFactor = 1.0f;
	float ToIntensityFactor = 1.0f;
	float LightTransitionElapsed = 0.0f;
	float LightTransitionDuration = 0.0f;
	bool bLightTransitioning = false;
	float FromTogglePitch = ToggleOnPitch;
	float ToTogglePitch = ToggleOnPitch;
	float ToggleTransitionElapsed = 0.0f;
	float ToggleTransitionDuration = 0.0f;
	bool bToggleTransitioning = false;

	UPROPERTY()
	TObjectPtr<UMaterialInstanceDynamic> ToggleMaterial;

	UPROPERTY()
	TObjectPtr<UMaterialInstanceDynamic> PanelMaterial;

	UPROPERTY()
	TObjectPtr<UMaterialInterface> ToggleParentMaterial;
};

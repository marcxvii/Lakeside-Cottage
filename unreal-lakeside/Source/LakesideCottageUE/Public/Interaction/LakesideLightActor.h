#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideLightActor.generated.h"

class ALight;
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

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Light")
	void SetLightOn(bool bNewOn);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Light")
	bool IsLightOn() const { return bIsOn; }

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
	virtual void BeginPlay() override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> SwitchMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UPointLightComponent> OwnPointLight;

private:
	void EnsureCachedIntensities();
	void ApplyLightState();

	bool bIsOn = true;
	TArray<float> CachedIntensities;
};

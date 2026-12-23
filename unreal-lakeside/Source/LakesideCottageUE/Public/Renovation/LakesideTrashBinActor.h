#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideTrashBinActor.generated.h"

class UBoxComponent;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Waste basket receptacle for renovation trash props.
 * Accepts both thrown trash overlapping the top opening and E-key drop while holding trash.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideTrashBinActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideTrashBinActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	FVector GetDropTargetLocation() const;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> BinMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> RimMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UBoxComponent> CatchZone;

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;

private:
	void ApplyVisuals();
	void ApplyUpgradedVisuals();
	UFUNCTION()
	void HandleCatchOverlap(UPrimitiveComponent* OverlappedComponent, AActor* OtherActor,
		UPrimitiveComponent* OtherComp, int32 OtherBodyIndex, bool bFromSweep, const FHitResult& SweepResult);

	void TriggerBounce();

	FVector BinBaseScale = FVector(0.46f, 0.46f, 0.48f);
	float DropTargetZ = 36.0f;
	float BounceTimer = 0.0f;
	bool bBouncing = false;
	bool bUsingCustomBinMesh = false;
};

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideSeatActor.generated.h"

class UBoxComponent;
class USceneComponent;

/**
 * Interactive viewpoint seat (log bench, chair, dock edge) allowing players to sit and look out.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideSeatActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideSeatActor();

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Seat")
	FTransform GetSitCameraTransform() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Seat")
	FVector GetStandLocation() const;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Seat")
	FText SitPromptText;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Seat")
	FText StandPromptText;

protected:
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	/** Invisible interaction volume wrapping an existing bench or chair mesh. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UBoxComponent> InteractBox;

	/** Desired eye location and forward view rotation while seated. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SitEyeAnchor;

	/** Safe standing position offset when the player stands back up. */
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> StandAnchor;
};

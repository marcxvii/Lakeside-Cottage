#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideInstallSlotActor.generated.h"

class ALakesideCarryItemActor;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Target drop-in pad for a heavy ALakesideCarryItemActor.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideInstallSlotActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideInstallSlotActor();

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void MarkInstalled(ALakesideCarryItemActor* Item, bool bSilent = false);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetSlotState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsOccupied() const { return bOccupied; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FName ExpectedCarryTag = TEXT("FirewoodRack");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FText SlotLabel;

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> GuidePadMesh;

private:
	bool bOccupied = false;
	TWeakObjectPtr<ALakesideCarryItemActor> InstalledItem;
};

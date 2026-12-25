#pragma once

#include "CoreMinimal.h"
#include "Engine/EngineTypes.h"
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

	// Landing celebration only (burst + toast/persist notify). Called once when a
	// non-silent install slide arrives; MarkInstalled(false) also calls it.
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void NotifyInstallLanded();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetSlotState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsOccupied() const { return bOccupied; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool HasLandedNotified() const { return bLandedNotified; }

	bool IsGuidePadVisible() const { return GuidePadMesh && GuidePadMesh->IsVisible(); }
	ECollisionEnabled::Type GetGuidePadCollisionEnabled() const
	{
		return GuidePadMesh ? GuidePadMesh->GetCollisionEnabled() : ECollisionEnabled::NoCollision;
	}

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
	bool bLandedNotified = false;
	TWeakObjectPtr<ALakesideCarryItemActor> InstalledItem;
};

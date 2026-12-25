#pragma once

#include "CoreMinimal.h"
#include "Engine/EngineTypes.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideCarryItemActor.generated.h"

class ALakesideInstallSlotActor;
class USceneComponent;
class UStaticMeshComponent;

/**
 * Heavy renovation prop carried two-handed at a slower pace and placed onto a matching
 * ALakesideInstallSlotActor (zero time pressure, physical weight feel).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideCarryItemActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideCarryItemActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void PickUp(ALakesideCharacter* Interactor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void PutDown(const FVector& WorldLocation, const FRotator& WorldRotation);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SnapInstallToSlot(ALakesideInstallSlotActor* Slot, bool bSilent = false);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetCarryState();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsCarried() const { return bIsCarried; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsInstalled() const { return bIsInstalled; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsInstallSliding() const { return bInstallSliding; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FVector GetVisualPivotRelativeScale() const
	{
		return VisualPivot ? VisualPivot->GetRelativeScale3D() : FVector::OneVector;
	}

	ECollisionEnabled::Type GetItemMeshCollisionEnabled() const
	{
		return ItemMesh ? ItemMesh->GetCollisionEnabled() : ECollisionEnabled::NoCollision;
	}

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FName CarryTag = TEXT("FirewoodRack");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FText ItemLabel;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FVector ItemScale = FVector(0.68f, 0.42f, 0.46f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FLinearColor ItemColor = FLinearColor(0.36f, 0.24f, 0.14f, 1.0f);

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	// Visible-piece pivot under SceneRoot. Bounce/squash acts here only;
	// hidden ItemMesh keeps its collision and footprint measurement unchanged.
	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> VisualPivot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> ItemMesh;

private:
	TWeakObjectPtr<ALakesideCharacter> CarryingCharacter;
	FTransform InitialTransform;
	bool bIsCarried = false;
	bool bIsInstalled = false;
	float BounceTimer = 0.0f;
	bool bBouncing = false;
	bool bInstallSliding = false;
	float InstallSlideTimer = 0.0f;
	FTransform InstallFromTransform;
	FTransform InstallToTransform;
	TWeakObjectPtr<ALakesideInstallSlotActor> PendingInstallSlot;
};

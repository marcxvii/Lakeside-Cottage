#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideTrashActor.generated.h"

class UStaticMeshComponent;

/**
 * Grabbable & throwable renovation trash prop.
 * Throws miss the bin? Automatically returns to the player's hand after settling so zero soft-locks occur.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideTrashActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideTrashActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void Grab(ALakesideCharacter* Interactor);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void Drop(const FVector& Impulse = FVector::ZeroVector);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ThrowFromCamera(ALakesideCharacter* Interactor, float ThrowSpeed = 680.0f);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void DepositIntoBin(const FVector& BinTargetLocation);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void ResetTrashState();

	/** Instantly marks this trash as cleared without the deposit animation (save restore). */
	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetClearedInstant();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsCleared() const { return bIsCleared; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	bool IsHeld() const { return bIsHeld; }

	bool IsDepositing() const { return bIsDepositing; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	UStaticMeshComponent* GetMeshComponent() const { return TrashMesh; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FText ItemLabel;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FLinearColor TrashColor = FLinearColor(0.56f, 0.44f, 0.30f, 1.0f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FVector BaseScale = FVector(0.28f, 0.24f, 0.20f);

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	bool bPreserveMeshMaterials = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Renovation")
	FString VisualMeshPath;

protected:
	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> TrashMesh;

private:
	void ApplyDefaultAppearance();
	void ApplyUpgradedVisuals();
	void ReturnToHand();

	TWeakObjectPtr<ALakesideCharacter> HoldingCharacter;
	FTransform InitialTransform;
	FVector DepositStartLoc = FVector::ZeroVector;
	FVector DepositTargetLoc = FVector::ZeroVector;
	float HeldVerticalOffset = 22.0f;

	bool bIsHeld = false;
	bool bIsThrown = false;
	bool bManualDrop = false;
	bool bIsDepositing = false;
	bool bIsCleared = false;
	float ThrownElapsed = 0.0f;
	float DepositAlpha = 0.0f;
	float HeldBobTime = 0.0f;
};

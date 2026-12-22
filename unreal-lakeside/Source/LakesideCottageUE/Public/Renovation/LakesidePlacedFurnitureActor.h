#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesidePlacedFurnitureActor.generated.h"

class USceneComponent;
class UStaticMeshComponent;

/**
 * Runtime-placed furniture actor storing PaidPrice for zero-loss full refunds on undo or pickup.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesidePlacedFurnitureActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesidePlacedFurnitureActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	void InitializeFurniture(FName InId, const FText& InName, int32 InPaidPrice, UStaticMesh* InMesh,
		const FVector& InScale, const FLinearColor& InTint);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	FName GetFurnitureId() const { return FurnitureId; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	FText GetDisplayName() const { return DisplayName; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	int32 GetPaidPrice() const { return PaidPrice; }

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> FurnitureMesh;

private:
	FName FurnitureId = NAME_None;
	FText DisplayName;
	int32 PaidPrice = 0;
	FVector TargetScale = FVector::OneVector;
	float PopTimer = 0.0f;
	bool bPopping = false;
};

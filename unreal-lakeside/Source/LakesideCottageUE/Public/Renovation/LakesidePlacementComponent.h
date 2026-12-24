#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Core/LakesideSaveGame.h"
#include "Renovation/LakesideRenovationTypes.h"
#include "LakesidePlacementComponent.generated.h"

class ALakesideCharacter;
class ALakesidePlacedFurnitureActor;
class UMaterialInstanceDynamic;
class UStaticMeshComponent;

/**
 * Raycast furniture placement mode with grid snap, 45/15-degree rotation,
 * green/red overlap validity highlight, Z undo, and X full-refund removal.
 */
UCLASS(ClassGroup = (Lakeside), meta = (BlueprintSpawnableComponent))
class LAKESIDECOTTAGEUE_API ULakesidePlacementComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	ULakesidePlacementComponent();

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	void SetPlacementActive(bool bActive);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	bool IsPlacementActive() const { return bIsActive; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	void CycleItem(int32 Direction = 1);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	void RotatePreview(float DeltaYawDegrees);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	bool TryPlaceCurrentItem();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	bool UndoLastPlacement();

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Furniture")
	bool RemoveFurniture(ALakesidePlacedFurnitureActor* Target);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	FLakesideFurnitureItem GetCurrentItem() const;

	FText GetPlacementHint() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	int32 GetPlacedCount() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Furniture")
	TArray<FLakesideSavedFurniture> GetPlacedFurnitureRecords() const;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	float PlacementReach = 450.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Furniture")
	float GridSnapSize = 12.5f;

protected:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

private:
	enum class EPlacementIssue : uint8 { None, NoSurface, WrongSurface, Unsupported, Blocked, Unaffordable };
	void UpdatePlacementFeedback(EPlacementIssue Issue);
	void EnsurePreviewActor();
	void DestroyPreviewActor();
	bool RestoreSavedFurniture();
	void SyncFurnitureToSave();
	void RefreshPreviewMesh();
	void UpdatePreviewTransform();
	void PruneInvalidPlaced();

	UPROPERTY(Transient)
	TObjectPtr<ALakesideCharacter> OwnerCharacter;

	UPROPERTY(Transient)
	TObjectPtr<AActor> PreviewActor;

	UPROPERTY(Transient)
	TObjectPtr<UStaticMeshComponent> PreviewMeshComp;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> PreviewMID;

	TArray<TWeakObjectPtr<ALakesidePlacedFurnitureActor>> UndoStack;

	int32 SelectedIndex = 0;
	float PreviewYaw = 0.0f;
	bool bIsActive = false;
	bool bRestoreAttempted = false;
	bool bHasValidSurface = false;
	bool bCurrentPlacementValid = false;
	FVector CurrentPlaceLocation = FVector::ZeroVector;
	EPlacementIssue PlacementIssue = EPlacementIssue::NoSurface;
};

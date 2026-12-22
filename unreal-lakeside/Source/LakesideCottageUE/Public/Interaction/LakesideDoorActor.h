#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Interaction/LakesideInteractable.h"
#include "LakesideDoorActor.generated.h"

class USceneComponent;
class UStaticMeshComponent;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnDoorStateChanged, bool, bIsOpen);

/**
 * Smooth hinged door with synchronized collision so players can block or walk through cleanly.
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideDoorActor : public AActor, public ILakesideInteractable
{
	GENERATED_BODY()

public:
	ALakesideDoorActor();

	virtual void Tick(float DeltaTime) override;

	// ILakesideInteractable
	virtual FText GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const override;
	virtual bool CanInteract_Implementation(ALakesideCharacter* Interactor) const override;
	virtual void Interact_Implementation(ALakesideCharacter* Interactor) override;

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Door")
	void SetOpen(bool bNewOpen, bool bInstant = false);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Door")
	bool IsOpen() const { return bIsOpen; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Door")
	UStaticMeshComponent* GetDoorMesh() const { return DoorMesh; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Door")
	FOnDoorStateChanged OnDoorStateChanged;

protected:
	virtual void BeginPlay() override;
	virtual void OnConstruction(const FTransform& Transform) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> SceneRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> DoorPivot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> DoorMesh;

	/** Local yaw offset (degrees) applied to DoorPivot when fully closed. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	float ClosedYaw = 0.0f;

	/** Local yaw offset (degrees) applied to DoorPivot when fully open. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	float OpenYaw = 95.0f;

	/** Interpolation speed for smooth swing. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door", meta = (ClampMin = "0.5"))
	float SwingSpeed = 5.5f;

	/** Initial open state on BeginPlay (and previewed in editor construction). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	bool bStartOpen = false;

	/** If true, disables physics collision while open (extra clearance for narrow frames). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	bool bDisableCollisionWhenOpen = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	FText OpenPromptText;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Door")
	FText ClosePromptText;

private:
	void ApplyDoorRotation(float YawDegrees);
	void UpdateDoorCollision(bool bMoving);

	bool bIsOpen = false;
	bool bIsMoving = false;
	float CurrentYaw = 0.0f;
	float TargetYaw = 0.0f;
};

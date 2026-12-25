#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Player/LakesideFootstepTypes.h"
#include "Renovation/LakesideRenovationTypes.h"
#include "LakesideCharacter.generated.h"

class ALakesideCarryItemActor;
class ALakesideSeatActor;
class ALakesideTrashActor;
class UCameraComponent;
class UInputAction;
class UInputMappingContext;
class ULakesideInteractComponent;
class ULakesidePlacementComponent;
class UMaterialInstanceDynamic;
class USceneComponent;
class USoundBase;
class UStaticMeshComponent;
struct FInputActionValue;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLakesideFootstep, ELakesideFootstepSurface, Surface);
DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FOnLakesideToolChanged, ELakesideTool, NewTool, FText, DetailText);

/**
 * First-person hiking & renovation character (166cm eye height, EnhancedInput, gentle head bob,
 * ground-surface footstep hook, interaction raycast, and viewpoint seating).
 */
UCLASS()
class LAKESIDECOTTAGEUE_API ALakesideCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	ALakesideCharacter();

	virtual void Tick(float DeltaTime) override;
	virtual void SetupPlayerInputComponent(class UInputComponent* PlayerInputComponent) override;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	UCameraComponent* GetFirstPersonCamera() const { return FirstPersonCamera; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	ULakesideInteractComponent* GetInteractComponent() const { return InteractComponent; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	ULakesidePlacementComponent* GetPlacementComponent() const { return PlacementComponent; }

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	ALakesideSeatActor* GetCurrentSeat() const { return CurrentSeat.Get(); }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetCurrentTool(ELakesideTool NewTool);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	ELakesideTool GetCurrentTool() const { return CurrentTool; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void CyclePaintColor();

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FLinearColor GetCurrentPaintColor() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FText GetCurrentPaintName() const;

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	FText GetToolDetailText() const;

	UStaticMeshComponent* GetToolHandleMeshComponent() const { return ToolHandleMesh; }

	UStaticMeshComponent* GetToolHeadMeshComponent() const { return ToolHeadMesh; }

	UStaticMeshComponent* GetToolFrameMeshComponent() const { return ToolFrameMesh; }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetHeldTrash(ALakesideTrashActor* Trash);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	ALakesideTrashActor* GetHeldTrash() const { return HeldTrash.Get(); }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Renovation")
	void SetCarriedItem(ALakesideCarryItemActor* Item);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Renovation")
	ALakesideCarryItemActor* GetCarriedItem() const { return CarriedItem.Get(); }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Feel")
	void TriggerCameraKick(float PitchDegrees, float DurationSeconds = 0.12f);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Player")
	void ToggleSeat(ALakesideSeatActor* Seat);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Player")
	void SetOpeningIntroLocked(bool bLocked);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Player")
	void SetMouseCaptured(bool bCapture);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	bool IsOpeningIntroLocked() const { return bOpeningIntroLocked; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Audio")
	FOnLakesideFootstep OnFootstep;

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Renovation")
	FOnLakesideToolChanged OnToolChanged;

	/** Optional EnhancedInput assets; runtime fallback bindings are created automatically if unset. */
	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputMappingContext> DefaultMappingContext;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> MoveAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> LookAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> SprintAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> InteractAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> JumpAction;

	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Lakeside|Input")
	TObjectPtr<UInputAction> TimeCycleAction;

	/** Movement speeds (cm/s) tuned for calm lakeside hiking. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Movement")
	float WalkSpeed = 280.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Movement")
	float SprintSpeed = 480.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|Movement")
	float LookSensitivity = 0.75f;

	/** Gentle head-bob parameters (zero motion-sickness philosophy). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|HeadBob")
	bool bEnableHeadBob = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|HeadBob")
	float BobAmplitudeZ = 2.2f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|HeadBob")
	float BobAmplitudeY = 1.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|HeadBob")
	float BobFrequencyWalk = 1.85f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Lakeside|HeadBob")
	float BobFrequencySprint = 2.65f;

	/** Footstep sound placeholders (plug CC0 WAV assets in M5). */
	UPROPERTY(EditDefaultsOnly, BlueprintReadWrite, Category = "Lakeside|Audio")
	TMap<ELakesideFootstepSurface, TSoftObjectPtr<USoundBase>> FootstepSounds;

protected:
	virtual void BeginPlay() override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UCameraComponent> FirstPersonCamera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<ULakesideInteractComponent> InteractComponent;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<ULakesidePlacementComponent> PlacementComponent;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<USceneComponent> ToolVisualPivot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> ToolHandleMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> ToolHeadMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Components")
	TObjectPtr<UStaticMeshComponent> ToolFrameMesh;

private:
	void EnsureInputAssets();
	void ApplyInputMapping();

	void SmallWindow();
	void QhdWindow();
	void BorderlessWindow();
	void HandleMove(const FInputActionValue& Value);
	void HandleLook(const FInputActionValue& Value);
	void HandleSprintStart();
	void HandleSprintEnd();
	void HandleInteract();
	void HandlePhone();
	void HandleComputer();
	void HandleToggleQuestTracker();
	void HandleReply();
	void HandleEscape();
	bool DeviceOpen() const;
	void HandleJumpStart();
	void HandleJumpEnd();
	void HandleCycleTime();

	void HandlePrimaryStart();
	void HandlePrimaryEnd();
	bool bMouseCaptured = true;
	void HandleToolHand();
	void HandleToolMop();
	void HandleToolHammer();
	void HandleToolRoller();
	void HandleToolFurniture();
	void HandleCyclePaint();
	void HandleRotateLeft();
	void HandleRotateRight();
	void HandleCycleFurniture();
	void HandleUndoFurniture();
	void HandleRemoveFurniture();

	float GetToolSpeedMultiplier() const;
	float GetHammerCooldownSeconds() const;
	int32 GetSaveToolLevel() const;
	void UpdateToolAction(float DeltaTime);
	void UpdateToolVisuals(float DeltaTime);
	void CancelPendingHammerStrike();
	void ExecutePendingHammerStrike();
	void RefreshToolVisualGeometry();
	void UpdateMovementSpeedForCarry();
	void UpdateCameraKick(float DeltaTime);

	void UpdateHeadBobAndFootsteps(float DeltaTime);
	ELakesideFootstepSurface DetectGroundSurface() const;
	void TriggerFootstep();

	/** Eye height relative to capsule center (88cm half-height + 78cm = 166cm eye height). */
	static constexpr float BaseCameraOffsetZ = 78.0f;

	UPROPERTY(Transient)
	TObjectPtr<UInputMappingContext> RuntimeMappingContext;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeMoveAction;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeLookAction;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeSprintAction;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeInteractAction;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeJumpAction;

	UPROPERTY(Transient)
	TObjectPtr<UInputAction> RuntimeTimeCycleAction;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> ToolHandleMID;

	UPROPERTY(Transient)
	TObjectPtr<UMaterialInstanceDynamic> ToolHeadMID;

	TWeakObjectPtr<ALakesideSeatActor> CurrentSeat;
	TWeakObjectPtr<ALakesideTrashActor> HeldTrash;
	TWeakObjectPtr<ALakesideCarryItemActor> CarriedItem;
	FVector PreSeatLocation = FVector::ZeroVector;
	FRotator PreSeatRotation = FRotator::ZeroRotator;

	ELakesideTool CurrentTool = ELakesideTool::Hand;
	int32 CurrentPaintIndex = 0;
	bool bPrimaryHeld = false;
	float ToolSwingPhase = 0.0f;
	bool bHammerStrikePending = false;
	float HammerCooldown = 0.0f;
	float CameraKickRemaining = 0.0f;
	float CameraKickDuration = 0.12f;
	float CameraKickPitch = 0.0f;
	float CameraKickApplied = 0.0f;

	bool bIsSprinting = false;
	bool bOpeningIntroLocked = false;
	float BobPhase = 0.0f;
	float PrevBobSin = 0.0f;
	float CurrentBobWeight = 0.0f;
};

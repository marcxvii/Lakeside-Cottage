#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "LakesideCharacter.generated.h"

class ALakesideSeatActor;
class UCameraComponent;
class UInputAction;
class UInputMappingContext;
class ULakesideInteractComponent;
class USoundBase;
struct FInputActionValue;

UENUM(BlueprintType)
enum class ELakesideFootstepSurface : uint8
{
	Grass UMETA(DisplayName = "Grass"),
	Wood UMETA(DisplayName = "Wood"),
	Stone UMETA(DisplayName = "Stone"),
	Water UMETA(DisplayName = "Water")
};

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnLakesideFootstep, ELakesideFootstepSurface, Surface);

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
	ALakesideSeatActor* GetCurrentSeat() const { return CurrentSeat.Get(); }

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Player")
	void ToggleSeat(ALakesideSeatActor* Seat);

	UFUNCTION(BlueprintCallable, Category = "Lakeside|Player")
	void SetOpeningIntroLocked(bool bLocked);

	UFUNCTION(BlueprintPure, Category = "Lakeside|Player")
	bool IsOpeningIntroLocked() const { return bOpeningIntroLocked; }

	UPROPERTY(BlueprintAssignable, Category = "Lakeside|Audio")
	FOnLakesideFootstep OnFootstep;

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

private:
	void EnsureInputAssets();
	void ApplyInputMapping();

	void HandleMove(const FInputActionValue& Value);
	void HandleLook(const FInputActionValue& Value);
	void HandleSprintStart();
	void HandleSprintEnd();
	void HandleInteract();
	void HandleJumpStart();
	void HandleJumpEnd();
	void HandleCycleTime();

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

	TWeakObjectPtr<ALakesideSeatActor> CurrentSeat;
	FVector PreSeatLocation = FVector::ZeroVector;
	FRotator PreSeatRotation = FRotator::ZeroRotator;

	bool bIsSprinting = false;
	bool bOpeningIntroLocked = false;
	float BobPhase = 0.0f;
	float PrevBobSin = 0.0f;
	float CurrentBobWeight = 0.0f;
};

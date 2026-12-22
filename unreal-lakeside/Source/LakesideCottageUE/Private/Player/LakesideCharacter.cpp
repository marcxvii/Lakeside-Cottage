#include "Player/LakesideCharacter.h"
#include "Camera/CameraComponent.h"
#include "CollisionQueryParams.h"
#include "Components/CapsuleComponent.h"
#include "Core/LakesideHUD.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Engine/LocalPlayer.h"
#include "Engine/World.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "InputAction.h"
#include "InputActionValue.h"
#include "InputCoreTypes.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"
#include "Interaction/LakesideSeatActor.h"
#include "Kismet/GameplayStatics.h"
#include "LakesideCottageUE.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "Player/LakesideInteractComponent.h"
#include "Sound/SoundBase.h"

ALakesideCharacter::ALakesideCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	// 176cm capsule total height, camera at +78cm above center => 166cm standing eye height.
	GetCapsuleComponent()->InitCapsuleSize(34.0f, 88.0f);

	FirstPersonCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FirstPersonCamera"));
	FirstPersonCamera->SetupAttachment(GetCapsuleComponent());
	FirstPersonCamera->SetRelativeLocation(FVector(0.0f, 0.0f, BaseCameraOffsetZ));
	FirstPersonCamera->bUsePawnControlRotation = true;
	FirstPersonCamera->SetFieldOfView(80.0f);

	InteractComponent = CreateDefaultSubobject<ULakesideInteractComponent>(TEXT("InteractComponent"));

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = true;
	bUseControllerRotationRoll = false;

	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	MoveComp->MaxWalkSpeed = WalkSpeed;
	MoveComp->MaxWalkSpeedCrouched = 170.0f;
	MoveComp->BrakingDecelerationWalking = 1400.0f;
	MoveComp->GroundFriction = 8.0f;
	MoveComp->JumpZVelocity = 340.0f;
	MoveComp->AirControl = 0.2f;
	MoveComp->MaxStepHeight = 35.0f;
	MoveComp->SetWalkableFloorAngle(48.0f);
}

void ALakesideCharacter::BeginPlay()
{
	Super::BeginPlay();

	EnsureInputAssets();
	ApplyInputMapping();

	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->MaxWalkSpeed = WalkSpeed;
	}
}

void ALakesideCharacter::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	UpdateHeadBobAndFootsteps(DeltaTime);
}

void ALakesideCharacter::EnsureInputAssets()
{
	if (!MoveAction)
	{
		RuntimeMoveAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeMove"));
		RuntimeMoveAction->ValueType = EInputActionValueType::Axis2D;
		MoveAction = RuntimeMoveAction;
	}
	if (!LookAction)
	{
		RuntimeLookAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeLook"));
		RuntimeLookAction->ValueType = EInputActionValueType::Axis2D;
		LookAction = RuntimeLookAction;
	}
	if (!SprintAction)
	{
		RuntimeSprintAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeSprint"));
		RuntimeSprintAction->ValueType = EInputActionValueType::Boolean;
		SprintAction = RuntimeSprintAction;
	}
	if (!InteractAction)
	{
		RuntimeInteractAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeInteract"));
		RuntimeInteractAction->ValueType = EInputActionValueType::Boolean;
		InteractAction = RuntimeInteractAction;
	}
	if (!JumpAction)
	{
		RuntimeJumpAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeJump"));
		RuntimeJumpAction->ValueType = EInputActionValueType::Boolean;
		JumpAction = RuntimeJumpAction;
	}
	if (!TimeCycleAction)
	{
		RuntimeTimeCycleAction = NewObject<UInputAction>(this, TEXT("IA_RuntimeTimeCycle"));
		RuntimeTimeCycleAction->ValueType = EInputActionValueType::Boolean;
		TimeCycleAction = RuntimeTimeCycleAction;
	}

	if (!DefaultMappingContext)
	{
		RuntimeMappingContext = NewObject<UInputMappingContext>(this, TEXT("IMC_RuntimeDefault"));

		auto AddSwizzle = [this](FEnhancedActionKeyMapping& Mapping)
		{
			UInputModifierSwizzleAxis* Swizzle = NewObject<UInputModifierSwizzleAxis>(this);
			Swizzle->Order = EInputAxisSwizzle::YXZ;
			Mapping.Modifiers.Add(Swizzle);
		};
		auto AddNegate = [this](FEnhancedActionKeyMapping& Mapping, bool bX, bool bY)
		{
			UInputModifierNegate* Negate = NewObject<UInputModifierNegate>(this);
			Negate->bX = bX;
			Negate->bY = bY;
			Negate->bZ = false;
			Mapping.Modifiers.Add(Negate);
		};

		// WASD + Arrow keys
		FEnhancedActionKeyMapping& WMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::W);
		AddSwizzle(WMap);

		FEnhancedActionKeyMapping& SMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::S);
		AddSwizzle(SMap);
		AddNegate(SMap, false, true);

		RuntimeMappingContext->MapKey(MoveAction, EKeys::D);

		FEnhancedActionKeyMapping& AMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::A);
		AddNegate(AMap, true, false);

		FEnhancedActionKeyMapping& UpMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::Up);
		AddSwizzle(UpMap);

		FEnhancedActionKeyMapping& DownMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::Down);
		AddSwizzle(DownMap);
		AddNegate(DownMap, false, true);

		RuntimeMappingContext->MapKey(MoveAction, EKeys::Right);

		FEnhancedActionKeyMapping& LeftMap = RuntimeMappingContext->MapKey(MoveAction, EKeys::Left);
		AddNegate(LeftMap, true, false);

		// Mouse look (invert Y per UE PlayerController convention so moving mouse up looks up)
		FEnhancedActionKeyMapping& LookMap = RuntimeMappingContext->MapKey(LookAction, EKeys::Mouse2D);
		AddNegate(LookMap, false, true);

		RuntimeMappingContext->MapKey(SprintAction, EKeys::LeftShift);
		RuntimeMappingContext->MapKey(InteractAction, EKeys::E);
		RuntimeMappingContext->MapKey(JumpAction, EKeys::SpaceBar);
		RuntimeMappingContext->MapKey(TimeCycleAction, EKeys::T);

		DefaultMappingContext = RuntimeMappingContext;
	}
}

void ALakesideCharacter::ApplyInputMapping()
{
	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC || !DefaultMappingContext)
	{
		return;
	}

	if (UEnhancedInputLocalPlayerSubsystem* Subsystem =
			ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
	{
		Subsystem->RemoveMappingContext(DefaultMappingContext);
		Subsystem->AddMappingContext(DefaultMappingContext, 0);
	}
}

void ALakesideCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);

	EnsureInputAssets();
	ApplyInputMapping();

	if (UEnhancedInputComponent* EIC = Cast<UEnhancedInputComponent>(PlayerInputComponent))
	{
		EIC->BindAction(MoveAction, ETriggerEvent::Triggered, this, &ALakesideCharacter::HandleMove);
		EIC->BindAction(LookAction, ETriggerEvent::Triggered, this, &ALakesideCharacter::HandleLook);
		EIC->BindAction(SprintAction, ETriggerEvent::Started, this, &ALakesideCharacter::HandleSprintStart);
		EIC->BindAction(SprintAction, ETriggerEvent::Completed, this, &ALakesideCharacter::HandleSprintEnd);
		EIC->BindAction(InteractAction, ETriggerEvent::Started, this, &ALakesideCharacter::HandleInteract);
		EIC->BindAction(JumpAction, ETriggerEvent::Started, this, &ALakesideCharacter::HandleJumpStart);
		EIC->BindAction(JumpAction, ETriggerEvent::Completed, this, &ALakesideCharacter::HandleJumpEnd);
		EIC->BindAction(TimeCycleAction, ETriggerEvent::Started, this, &ALakesideCharacter::HandleCycleTime);
	}
	else
	{
		UE_LOG(LogLakeside, Error, TEXT("LakesideCharacter requires EnhancedInputComponent."));
	}
}

void ALakesideCharacter::HandleMove(const FInputActionValue& Value)
{
	if (!Controller || CurrentSeat.IsValid() || bOpeningIntroLocked)
	{
		return;
	}

	const FVector2D Axis = Value.Get<FVector2D>();
	if (FMath::Abs(Axis.Y) > KINDA_SMALL_NUMBER)
	{
		AddMovementInput(GetActorForwardVector(), Axis.Y);
	}
	if (FMath::Abs(Axis.X) > KINDA_SMALL_NUMBER)
	{
		AddMovementInput(GetActorRightVector(), Axis.X);
	}
}

void ALakesideCharacter::HandleLook(const FInputActionValue& Value)
{
	if (!Controller || bOpeningIntroLocked)
	{
		return;
	}

	const FVector2D Axis = Value.Get<FVector2D>();
	AddControllerYawInput(Axis.X * LookSensitivity);
	AddControllerPitchInput(Axis.Y * LookSensitivity);
}

void ALakesideCharacter::HandleSprintStart()
{
	bIsSprinting = true;
	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->MaxWalkSpeed = SprintSpeed;
	}
}

void ALakesideCharacter::HandleSprintEnd()
{
	bIsSprinting = false;
	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->MaxWalkSpeed = WalkSpeed;
	}
}

void ALakesideCharacter::HandleInteract()
{
	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()))
		{
			if (HUD->IsOpeningIntroVisible())
			{
				HUD->DismissOpeningIntro();
				return;
			}
		}
	}
	if (InteractComponent)
	{
		InteractComponent->TryInteract();
	}
}

void ALakesideCharacter::HandleJumpStart()
{
	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()))
		{
			if (HUD->IsOpeningIntroVisible())
			{
				HUD->DismissOpeningIntro();
				return;
			}
		}
	}
	if (CurrentSeat.IsValid())
	{
		ToggleSeat(CurrentSeat.Get());
		return;
	}
	Jump();
}

void ALakesideCharacter::HandleJumpEnd()
{
	StopJumping();
}

void ALakesideCharacter::HandleCycleTime()
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideTimeOfDaySubsystem* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>())
		{
			TimeSub->CyclePreset();
		}
	}
}

void ALakesideCharacter::ToggleSeat(ALakesideSeatActor* Seat)
{
	if (!IsValid(Seat))
	{
		return;
	}

	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	if (CurrentSeat.IsValid() && CurrentSeat.Get() == Seat)
	{
		// Stand back up
		const FVector StandLoc = Seat->GetStandLocation();
		CurrentSeat.Reset();
		SetActorLocation(StandLoc, false, nullptr, ETeleportType::TeleportPhysics);
		if (MoveComp)
		{
			MoveComp->SetMovementMode(MOVE_Walking);
		}
		GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		if (Controller)
		{
			Controller->SetControlRotation(FRotator(0.0f, PreSeatRotation.Yaw, 0.0f));
		}
		UE_LOG(LogLakeside, Log, TEXT("Stood up from seat %s"), *Seat->GetActorNameOrLabel());
		return;
	}

	// Sit down
	PreSeatLocation = GetActorLocation();
	PreSeatRotation = Controller ? Controller->GetControlRotation() : GetActorRotation();
	CurrentSeat = Seat;

	if (MoveComp)
	{
		MoveComp->StopMovementImmediately();
		MoveComp->DisableMovement();
	}
	GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);

	const FTransform EyeTransform = Seat->GetSitCameraTransform();
	SetActorLocation(EyeTransform.GetLocation() - FVector(0.0f, 0.0f, BaseCameraOffsetZ), false, nullptr, ETeleportType::TeleportPhysics);
	if (FirstPersonCamera)
	{
		FirstPersonCamera->SetRelativeLocation(FVector(0.0f, 0.0f, BaseCameraOffsetZ));
	}
	if (Controller)
	{
		Controller->SetControlRotation(EyeTransform.Rotator());
	}
	UE_LOG(LogLakeside, Log, TEXT("Sat down at seat %s"), *Seat->GetActorNameOrLabel());
}

void ALakesideCharacter::SetOpeningIntroLocked(bool bLocked)
{
	if (bOpeningIntroLocked == bLocked)
	{
		return;
	}
	bOpeningIntroLocked = bLocked;

	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	if (bOpeningIntroLocked)
	{
		if (MoveComp)
		{
			MoveComp->StopMovementImmediately();
			MoveComp->DisableMovement();
		}
		BobPhase = 0.0f;
		PrevBobSin = 0.0f;
		CurrentBobWeight = 0.0f;
		if (FirstPersonCamera)
		{
			FirstPersonCamera->SetRelativeLocation(FVector(0.0f, 0.0f, BaseCameraOffsetZ));
		}
	}
	else if (!CurrentSeat.IsValid() && MoveComp)
	{
		MoveComp->SetMovementMode(MOVE_Walking);
	}
}

void ALakesideCharacter::UpdateHeadBobAndFootsteps(float DeltaTime)
{
	if (!FirstPersonCamera)
	{
		return;
	}

	if (bOpeningIntroLocked)
	{
		FirstPersonCamera->SetRelativeLocation(FVector(0.0f, 0.0f, BaseCameraOffsetZ));
		return;
	}

	const UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	const bool bMovingOnGround = MoveComp && MoveComp->IsMovingOnGround() && !CurrentSeat.IsValid();
	const float PlanarSpeed = GetVelocity().Size2D();
	const float TargetWeight = (bEnableHeadBob && bMovingOnGround && PlanarSpeed > 25.0f)
		? FMath::Clamp(PlanarSpeed / WalkSpeed, 0.0f, 1.35f)
		: 0.0f;

	CurrentBobWeight = FMath::FInterpTo(CurrentBobWeight, TargetWeight, DeltaTime, 8.0f);

	if (CurrentBobWeight > 0.01f)
	{
		const float Freq = bIsSprinting ? BobFrequencySprint : BobFrequencyWalk;
		BobPhase += DeltaTime * Freq * UE_TWO_PI;
		if (BobPhase > UE_TWO_PI)
		{
			BobPhase -= UE_TWO_PI;
		}

		const float SinVal = FMath::Sin(BobPhase);
		const float OffsetZ = SinVal * BobAmplitudeZ * CurrentBobWeight;
		const float OffsetY = FMath::Cos(BobPhase * 0.5f) * BobAmplitudeY * CurrentBobWeight;
		FirstPersonCamera->SetRelativeLocation(FVector(0.0f, OffsetY, BaseCameraOffsetZ + OffsetZ));

		// Trigger footstep cleanly at bottom trough of each step cycle.
		if (bMovingOnGround && PrevBobSin >= 0.0f && SinVal < 0.0f)
		{
			TriggerFootstep();
		}
		PrevBobSin = SinVal;
	}
	else
	{
		PrevBobSin = 0.0f;
		const FVector CurrentLoc = FirstPersonCamera->GetRelativeLocation();
		FirstPersonCamera->SetRelativeLocation(
			FMath::VInterpTo(CurrentLoc, FVector(0.0f, 0.0f, BaseCameraOffsetZ), DeltaTime, 10.0f));
	}
}

ELakesideFootstepSurface ALakesideCharacter::DetectGroundSurface() const
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return ELakesideFootstepSurface::Grass;
	}

	const FVector Start = GetActorLocation();
	const FVector End = Start - FVector(0.0f, 0.0f, 125.0f);

	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideFootstep), false, this);
	Params.bReturnPhysicalMaterial = true;

	if (!World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
	{
		return ELakesideFootstepSurface::Grass;
	}

	if (const UPhysicalMaterial* PhysMat = Hit.PhysMaterial.Get())
	{
		const FString Name = PhysMat->GetName().ToLower();
		if (Name.Contains(TEXT("wood")) || Name.Contains(TEXT("plank")))
		{
			return ELakesideFootstepSurface::Wood;
		}
		if (Name.Contains(TEXT("stone")) || Name.Contains(TEXT("rock")) || Name.Contains(TEXT("gravel")))
		{
			return ELakesideFootstepSurface::Stone;
		}
		if (Name.Contains(TEXT("water")))
		{
			return ELakesideFootstepSurface::Water;
		}
	}

	if (const AActor* HitActor = Hit.GetActor())
	{
		const FString Label = HitActor->GetActorNameOrLabel().ToLower();
		if (Label.Contains(TEXT("cabin")) || Label.Contains(TEXT("porch")) || Label.Contains(TEXT("deck")) || Label.Contains(TEXT("step")) || Label.Contains(TEXT("floor")) || Label.Contains(TEXT("bridge")))
		{
			return ELakesideFootstepSurface::Wood;
		}
		if (Label.Contains(TEXT("rock")) || Label.Contains(TEXT("stone")) || Label.Contains(TEXT("terrace")) || Label.Contains(TEXT("cliff")))
		{
			return ELakesideFootstepSurface::Stone;
		}
		if (Label.Contains(TEXT("lake")) || Label.Contains(TEXT("water")))
		{
			return ELakesideFootstepSurface::Water;
		}
	}

	return ELakesideFootstepSurface::Grass;
}

void ALakesideCharacter::TriggerFootstep()
{
	const ELakesideFootstepSurface Surface = DetectGroundSurface();
	OnFootstep.Broadcast(Surface);

	if (const TSoftObjectPtr<USoundBase>* SoundPtr = FootstepSounds.Find(Surface))
	{
		if (USoundBase* Sound = SoundPtr->LoadSynchronous())
		{
			UGameplayStatics::PlaySoundAtLocation(this, Sound, GetActorLocation() - FVector(0.0f, 0.0f, 80.0f), 0.35f);
		}
	}
}

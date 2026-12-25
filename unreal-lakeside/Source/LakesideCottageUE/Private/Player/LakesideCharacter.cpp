#include "Player/LakesideCharacter.h"
#include "Camera/CameraComponent.h"
#include "CollisionQueryParams.h"
#include "Components/CapsuleComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Core/LakesideHUD.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Engine/LocalPlayer.h"
#include "Engine/GameViewportClient.h"
#include "GameFramework/GameUserSettings.h"
#include "Widgets/SWindow.h"
#include "Engine/StaticMesh.h"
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
#include "Interaction/LakesideInteractable.h"
#include "Interaction/LakesideSeatActor.h"
#include "Kismet/GameplayStatics.h"
#include "LakesideCottageUE.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "Player/LakesideInteractComponent.h"
#include "Renovation/LakesideCarryItemActor.h"
#include "Renovation/LakesideDirtActor.h"
#include "Renovation/LakesidePaintWallActor.h"
#include "Renovation/LakesidePlacedFurnitureActor.h"
#include "Renovation/LakesidePlacementComponent.h"
#include "Renovation/LakesideRenovationSubsystem.h"
#include "Renovation/LakesideRepairSpotActor.h"
#include "Renovation/LakesideTrashActor.h"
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
	PlacementComponent = CreateDefaultSubobject<ULakesidePlacementComponent>(TEXT("PlacementComponent"));

	ToolVisualPivot = CreateDefaultSubobject<USceneComponent>(TEXT("ToolVisualPivot"));
	ToolVisualPivot->SetupAttachment(FirstPersonCamera);
	ToolVisualPivot->SetRelativeLocation(FVector(42.0f, 22.0f, -26.0f));
	ToolVisualPivot->SetVisibility(false, true);

	ToolHandleMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToolHandleMesh"));
	ToolHandleMesh->SetupAttachment(ToolVisualPivot);
	ToolHandleMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ToolHandleMesh->SetCastShadow(false);
	ToolHandleMesh->bDisallowNanite = true;

	ToolHeadMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToolHeadMesh"));
	ToolHeadMesh->SetupAttachment(ToolVisualPivot);
	ToolHeadMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ToolHeadMesh->SetCastShadow(false);
	ToolHeadMesh->bDisallowNanite = true;

	ToolFrameMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToolFrameMesh"));
	ToolFrameMesh->SetupAttachment(ToolVisualPivot);
	ToolFrameMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ToolFrameMesh->SetCastShadow(false);
	ToolFrameMesh->bDisallowNanite = true;
	ToolFrameMesh->SetVisibility(false);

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

	if (UStaticMesh* Cyl = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder")))
	{
		ToolHandleMesh->SetStaticMesh(Cyl);
		ToolHeadMesh->SetStaticMesh(Cyl);
		ToolFrameMesh->SetStaticMesh(Cyl);
	}
	if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial())
	{
		ToolHandleMID = UMaterialInstanceDynamic::Create(BaseMat, this);
		ToolHeadMID = UMaterialInstanceDynamic::Create(BaseMat, this);
		ToolHandleMesh->SetMaterial(0, ToolHandleMID);
		ToolHeadMesh->SetMaterial(0, ToolHeadMID);
	}
	if (UWorld* World = GetWorld())
	{
		if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
		{
			ULakesideRenovationSubsystem* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			const int32 SwatchCount = Reno ? Reno->GetPaintSwatches().Num() : 5;
			CurrentPaintIndex = SwatchCount > 0 ? SaveSub->GetSelectedPaintIndex() % SwatchCount : 0;
		}
	}
	RefreshToolVisualGeometry();
}

void ALakesideCharacter::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	UpdateHeadBobAndFootsteps(DeltaTime);
	UpdateCameraKick(DeltaTime);
	UpdateToolAction(DeltaTime);
	UpdateToolVisuals(DeltaTime);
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

	if (GetWorld()->WorldType == EWorldType::Game)
	{
		PlayerInputComponent->BindKey(EKeys::F6, IE_Pressed, this, &ALakesideCharacter::SmallWindow);
		PlayerInputComponent->BindKey(EKeys::F7, IE_Pressed, this, &ALakesideCharacter::QhdWindow);
		PlayerInputComponent->BindKey(EKeys::F8, IE_Pressed, this, &ALakesideCharacter::BorderlessWindow);
	}
	PlayerInputComponent->BindKey(EKeys::M, IE_Pressed, this, &ALakesideCharacter::HandlePhone);
	PlayerInputComponent->BindKey(EKeys::F, IE_Pressed, this, &ALakesideCharacter::HandleComputer);
	PlayerInputComponent->BindKey(EKeys::L, IE_Pressed, this, &ALakesideCharacter::HandleToggleQuestTracker);
	PlayerInputComponent->BindKey(EKeys::Enter, IE_Pressed, this, &ALakesideCharacter::HandleReply);
	PlayerInputComponent->BindKey(EKeys::Escape, IE_Pressed, this, &ALakesideCharacter::HandleEscape);

	// Direct lightweight bindings for M2 renovation tools & placement controls
	PlayerInputComponent->BindKey(EKeys::LeftMouseButton, IE_Pressed, this, &ALakesideCharacter::HandlePrimaryStart);
	PlayerInputComponent->BindKey(EKeys::LeftMouseButton, IE_Released, this, &ALakesideCharacter::HandlePrimaryEnd);
	PlayerInputComponent->BindKey(EKeys::One, IE_Pressed, this, &ALakesideCharacter::HandleToolHand);
	PlayerInputComponent->BindKey(EKeys::Two, IE_Pressed, this, &ALakesideCharacter::HandleToolMop);
	PlayerInputComponent->BindKey(EKeys::Three, IE_Pressed, this, &ALakesideCharacter::HandleToolHammer);
	PlayerInputComponent->BindKey(EKeys::Four, IE_Pressed, this, &ALakesideCharacter::HandleToolRoller);
	PlayerInputComponent->BindKey(EKeys::Five, IE_Pressed, this, &ALakesideCharacter::HandleToolFurniture);
	PlayerInputComponent->BindKey(EKeys::C, IE_Pressed, this, &ALakesideCharacter::HandleCyclePaint);
	PlayerInputComponent->BindKey(EKeys::Q, IE_Pressed, this, &ALakesideCharacter::HandleRotateLeft);
	PlayerInputComponent->BindKey(EKeys::R, IE_Pressed, this, &ALakesideCharacter::HandleRotateRight);
	PlayerInputComponent->BindKey(EKeys::Tab, IE_Pressed, this, &ALakesideCharacter::HandleCycleFurniture);
	PlayerInputComponent->BindKey(EKeys::Z, IE_Pressed, this, &ALakesideCharacter::HandleUndoFurniture);
	PlayerInputComponent->BindKey(EKeys::X, IE_Pressed, this, &ALakesideCharacter::HandleRemoveFurniture);
}

namespace
{
	void ApplyPlayWindow(UWorld* World, FIntPoint Size)
	{
		UGameUserSettings* Settings = UGameUserSettings::GetGameUserSettings();
		UGameViewportClient* Viewport = World->GetGameViewport();
		const TSharedPtr<SWindow> Window = Viewport ? Viewport->GetWindow() : nullptr;
		if (!Settings || !Window) return;

		const FSlateRect Bounds = Window->GetFullScreenInfo();
		const FIntPoint Display(FMath::RoundToInt(Bounds.GetSize().X), FMath::RoundToInt(Bounds.GetSize().Y));
		if (Display.X <= 0 || Display.Y <= 0) return;
		const bool bFill = Size.X >= Display.X || Size.Y >= Display.Y || Size == FIntPoint::ZeroValue;
		Settings->SetFullscreenMode(bFill ? EWindowMode::WindowedFullscreen : EWindowMode::Windowed);
		Settings->SetScreenResolution(bFill ? Display : Size);
		// Do not reapply the launcher's initial -ResX/-ResY on every switch.
		Settings->ApplyResolutionSettings(false);
		UE_LOG(LogLakeside, Log, TEXT("PlayWindow monitor=%s requested=%s borderless=%d"),
			*Display.ToString(), *Settings->GetScreenResolution().ToString(), bFill);
	}
}

void ALakesideCharacter::SmallWindow() { ApplyPlayWindow(GetWorld(), FIntPoint(1600, 900)); }
void ALakesideCharacter::QhdWindow() { ApplyPlayWindow(GetWorld(), FIntPoint(2560, 1440)); }
void ALakesideCharacter::BorderlessWindow() { ApplyPlayWindow(GetWorld(), FIntPoint::ZeroValue); }

void ALakesideCharacter::HandleMove(const FInputActionValue& Value)
{
	if (!Controller || CurrentSeat.IsValid() || bOpeningIntroLocked || DeviceOpen())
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
	if (!Controller || bOpeningIntroLocked || !bMouseCaptured || DeviceOpen())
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
	UpdateMovementSpeedForCarry();
}

void ALakesideCharacter::HandleSprintEnd()
{
	bIsSprinting = false;
	UpdateMovementSpeedForCarry();
}

bool ALakesideCharacter::DeviceOpen() const
{
	auto* PC = Cast<APlayerController>(GetController());
	auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr;
	return HUD && HUD->IsDeviceOpen();
}

void ALakesideCharacter::HandlePhone()
{
	auto* PC = Cast<APlayerController>(GetController());
	if (auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr)
	{
		CancelPendingHammerStrike();
		HandlePrimaryEnd();
		if (!HUD->AnswerArrivalCall()) HUD->ToggleDevice(false);
	}
}

void ALakesideCharacter::HandleComputer()
{
	auto* PC = Cast<APlayerController>(GetController());
	if (auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr)
	{
		CancelPendingHammerStrike();
		HandlePrimaryEnd();
		HUD->ToggleDevice(true);
	}
}

void ALakesideCharacter::HandleToggleQuestTracker()
{
	auto* PC = Cast<APlayerController>(GetController());
	if (auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr)
	{
		HUD->ToggleQuestTracker();
	}
}

void ALakesideCharacter::HandleReply()
{
	auto* PC = Cast<APlayerController>(GetController());
	if (auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr) HUD->Respond();
}

void ALakesideCharacter::SetMouseCaptured(bool bCapture)
{
	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC)
	{
		return;
	}
	bMouseCaptured = bCapture;
	PC->bShowMouseCursor = !bCapture;
	if (bCapture)
	{
		PC->SetInputMode(FInputModeGameOnly());
	}
	else
	{
		PC->SetInputMode(FInputModeGameAndUI()
			.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock)
			.SetHideCursorDuringCapture(false));
	}
}

void ALakesideCharacter::HandleEscape()
{
	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC)
	{
		return;
	}
	if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()))
	{
		if (HUD->IsDeviceOpen())
		{
			HUD->CloseDevice();
			return;
		}
	}
	// During the opening intro Esc does nothing (E/Space dismisses it); keep the
	// capture toggle out of the locked intro so its guards stay consistent.
	if (bOpeningIntroLocked)
	{
		return;
	}
	// No device open: Esc releases/recaptures the mouse so the windowed game
	// window can be moved/resized. Stop any held tool action on release.
	if (bMouseCaptured)
	{
		CancelPendingHammerStrike();
		HandlePrimaryEnd();
	}
	SetMouseCaptured(!bMouseCaptured);
}

void ALakesideCharacter::HandleInteract()
{
	if (DeviceOpen()) return;
	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()))
		{
			if (HUD->IsOpeningIntroVisible())
			{
				HUD->AdvanceOpeningIntro();
				return;
			}
		}
	}

	// If holding trash and not aiming at a trash bin, E drops it cleanly.
	if (ALakesideTrashActor* Trash = HeldTrash.Get())
	{
		if (InteractComponent && InteractComponent->TryInteract())
		{
			return;
		}
		Trash->Drop();
		return;
	}

	// If carrying a heavy item and aiming at an install slot, install it; otherwise put it down.
	if (ALakesideCarryItemActor* Carry = CarriedItem.Get())
	{
		if (InteractComponent && InteractComponent->TryInteract())
		{
			return;
		}
		const FVector DropLoc = GetActorLocation() + GetActorForwardVector() * 105.0f - FVector(0.0f, 0.0f, 88.0f);
		Carry->PutDown(DropLoc, FRotator(0.0f, GetActorRotation().Yaw, 0.0f));
		return;
	}

	if (InteractComponent)
	{
		InteractComponent->TryInteract();
	}
}

void ALakesideCharacter::HandleJumpStart()
{
	if (DeviceOpen()) return;
	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()))
		{
			if (HUD->IsOpeningIntroVisible())
			{
				HUD->AdvanceOpeningIntro();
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
	if (DeviceOpen()) return;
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
	CancelPendingHammerStrike();
	HandlePrimaryEnd();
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
		CancelPendingHammerStrike();
		HandlePrimaryEnd();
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
		// Explicit surface tags win when present (Surface_Wood / Surface_Stone / Surface_Water).
		for (const FName& Tag : HitActor->Tags)
		{
			const FString TagStr = Tag.ToString().ToLower();
			if (TagStr.Contains(TEXT("surface_wood")))
			{
				return ELakesideFootstepSurface::Wood;
			}
			if (TagStr.Contains(TEXT("surface_stone")) || TagStr.Contains(TEXT("surface_rock")))
			{
				return ELakesideFootstepSurface::Stone;
			}
			if (TagStr.Contains(TEXT("surface_water")))
			{
				return ELakesideFootstepSurface::Water;
			}
		}

		// Label heuristics, most-specific first: "shed_floor" contains "floor", so the
		// stone branch must run before the generic wood/floor branch or it is unreachable.
		// NOTE: labels are editor/PIE data; in packaged builds this falls through to
		// Grass unless surface tags or physical materials name the surface.
		const FString Label = HitActor->GetActorNameOrLabel().ToLower();
		if (Label.Contains(TEXT("shed_floor")) || Label.Contains(TEXT("shore")) || Label.Contains(TEXT("gravel")) || Label.Contains(TEXT("rock")) || Label.Contains(TEXT("stone")) || Label.Contains(TEXT("terrace")) || Label.Contains(TEXT("cliff")))
		{
			return ELakesideFootstepSurface::Stone;
		}
		if (Label.Contains(TEXT("lake")) || Label.Contains(TEXT("water")))
		{
			return ELakesideFootstepSurface::Water;
		}
		if (Label.Contains(TEXT("cabin")) || Label.Contains(TEXT("porch")) || Label.Contains(TEXT("deck")) || Label.Contains(TEXT("step")) || Label.Contains(TEXT("floor")) || Label.Contains(TEXT("bridge")) || Label.Contains(TEXT("boardwalk")))
		{
			return ELakesideFootstepSurface::Wood;
		}
	}

	return ELakesideFootstepSurface::Grass;
}

void ALakesideCharacter::TriggerFootstep()
{
	const ELakesideFootstepSurface Surface = DetectGroundSurface();
	OnFootstep.Broadcast(Surface);

	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			// Only skip the legacy fallback when the subsystem actually played a sound;
			// a missing asset must not silence footsteps entirely.
			if (Audio->PlayFootstep(Surface, bIsSprinting))
			{
				return;
			}
		}
	}
	if (const TSoftObjectPtr<USoundBase>* SoundPtr = FootstepSounds.Find(Surface))
	{
		if (USoundBase* Sound = SoundPtr->LoadSynchronous())
		{
			UGameplayStatics::PlaySoundAtLocation(this, Sound, GetActorLocation() - FVector(0.0f, 0.0f, 80.0f), 0.35f);
		}
	}
}

void ALakesideCharacter::SetCurrentTool(ELakesideTool NewTool)
{
	if (CurrentTool == NewTool)
	{
		return;
	}

	CancelPendingHammerStrike();

	if (bPrimaryHeld && CurrentTool == ELakesideTool::Roller)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Reno->FlushWallPaintSave();
			}
		}
	}
	bPrimaryHeld = false;
	if (NewTool != ELakesideTool::Hand)
	{
		if (ALakesideTrashActor* Trash = HeldTrash.Get())
		{
			Trash->Drop();
		}
		if (ALakesideCarryItemActor* Carry = CarriedItem.Get())
		{
			const FVector DropLoc = GetActorLocation() + GetActorForwardVector() * 105.0f - FVector(0.0f, 0.0f, 88.0f);
			Carry->PutDown(DropLoc, FRotator(0.0f, GetActorRotation().Yaw, 0.0f));
			if (Carry->IsCarried()) return;
		}
	}

	CurrentTool = NewTool;
	ToolSwingPhase = 0.0f;

	if (PlacementComponent)
	{
		PlacementComponent->SetPlacementActive(CurrentTool == ELakesideTool::Furniture);
	}

	RefreshToolVisualGeometry();
	OnToolChanged.Broadcast(CurrentTool, GetToolDetailText());
}

void ALakesideCharacter::CyclePaintColor()
{
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (!Sub || Sub->GetPaintSwatches().Num() == 0)
	{
		return;
	}
	CurrentPaintIndex = (CurrentPaintIndex + 1) % Sub->GetPaintSwatches().Num();
	if (ULakesideSaveGameSubsystem* SaveSub = GetWorld() ? GetWorld()->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr)
	{
		SaveSub->SetSelectedPaintIndex(CurrentPaintIndex, !Sub->IsPersistSuppressedForPreview());
	}
	RefreshToolVisualGeometry();
	OnToolChanged.Broadcast(CurrentTool, GetToolDetailText());
	Sub->EmitToast(FText::Format(FText::FromString(TEXT("漆色已换为 {0}")), GetCurrentPaintName()), 2.0f);
}

FLinearColor ALakesideCharacter::GetCurrentPaintColor() const
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			if (Sub->GetPaintSwatches().IsValidIndex(CurrentPaintIndex))
			{
				return Sub->GetPaintSwatches()[CurrentPaintIndex].Color;
			}
		}
	}
	return FLinearColor(0.90f, 0.86f, 0.78f, 1.0f);
}

FText ALakesideCharacter::GetCurrentPaintName() const
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			if (Sub->GetPaintSwatches().IsValidIndex(CurrentPaintIndex))
			{
				return Sub->GetPaintSwatches()[CurrentPaintIndex].Name;
			}
		}
	}
	return FText::FromString(TEXT("暖米白"));
}

int32 ALakesideCharacter::GetSaveToolLevel() const
{
	UWorld* World = GetWorld();
	ULakesideSaveGameSubsystem* Sub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	return Sub ? Sub->GetToolLevel() : 1;
}

float ALakesideCharacter::GetToolSpeedMultiplier() const
{
	return GetSaveToolLevel() >= 2 ? 1.4f : 1.0f;
}

float ALakesideCharacter::GetHammerCooldownSeconds() const
{
	return GetSaveToolLevel() >= 2 ? 0.16f : 0.24f;
}

FText ALakesideCharacter::GetToolDetailText() const
{
	AActor* Focused = InteractComponent ? InteractComponent->GetFocusedActor() : nullptr;
	const bool bFocusCanInteract = IsValid(Focused) && Focused->Implements<ULakesideInteractable>() &&
		ILakesideInteractable::Execute_CanInteract(Focused, const_cast<ALakesideCharacter*>(this));
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Reno = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	const FLakesideRenovationStats Stats = Reno ? Reno->GetStats() : FLakesideRenovationStats();
	const bool bTier2 = GetSaveToolLevel() >= 2;
	switch (CurrentTool)
	{
	case ELakesideTool::Mop:
		if (Reno && Stats.DirtTotal > 0 && Stats.DirtCleaned >= Stats.DirtTotal)
		{
			return FText::FromString(TEXT("污渍都已擦净\n按 1 收起拖把"));
		}
		if (bFocusCanInteract && Cast<ALakesideDirtActor>(Focused))
		{
			return FText::FromString(bTier2 ? TEXT("按 1 收起拖把\n二级拖把，擦得更快") : TEXT("按 1 收起拖把"));
		}
		return FText::FromString(bTier2 ? TEXT("按住左键擦掉污渍\n二级拖把，擦得更快") : TEXT("按住左键擦掉污渍"));
	case ELakesideTool::Hammer:
		if (Reno && Stats.RepairsTotal > 0 && Stats.RepairsDone >= Stats.RepairsTotal)
		{
			return FText::FromString(TEXT("木板都已钉牢\n按 1 收起锤子"));
		}
		if (bFocusCanInteract && Cast<ALakesideRepairSpotActor>(Focused))
		{
			return FText::FromString(bTier2 ? TEXT("按 1 收起锤子\n二级锤子，敲得更快") : TEXT("按 1 收起锤子"));
		}
		return FText::FromString(bTier2 ? TEXT("点击左键钉牢木板\n二级锤子，敲得更快") : TEXT("点击左键钉牢木板"));
	case ELakesideTool::Roller:
		if (bFocusCanInteract && Cast<ALakesidePaintWallActor>(Focused))
		{
			return FText::Format(FText::FromString(TEXT("按 C 换色\n当前漆色 {0}")), GetCurrentPaintName());
		}
		return FText::Format(FText::FromString(TEXT("按住左键刷墙，按 C 换色\n当前漆色 {0}")), GetCurrentPaintName());
	case ELakesideTool::Furniture:
		if (PlacementComponent)
		{
			const FLakesideFurnitureItem Item = PlacementComponent->GetCurrentItem();
			ULakesideWalletSubsystem* Wallet = World ? World->GetSubsystem<ULakesideWalletSubsystem>() : nullptr;
			const int32 Balance = Wallet ? Wallet->GetBalance() : 0;
			return FText::Format(FText::FromString(TEXT("{0}要 ¥{1}，余额 ¥{2}\n{3}\n按 Q 或 R 旋转，按住 Shift 小幅旋转\n按 Tab 换家具，按 5 退出\n按 Z 撤销，对准家具按 X 收起退款")), Item.DisplayName, FText::AsNumber(Item.Price), FText::AsNumber(Balance), PlacementComponent->GetPlacementHint());
		}
		return FText::FromString(TEXT("摆放模式"));
	default:
		return FText::GetEmpty();
	}
}

void ALakesideCharacter::SetHeldTrash(ALakesideTrashActor* Trash)
{
	HeldTrash = Trash;
	if (Trash) SetCurrentTool(ELakesideTool::Hand);
	OnToolChanged.Broadcast(CurrentTool, GetToolDetailText());
}

void ALakesideCharacter::SetCarriedItem(ALakesideCarryItemActor* Item)
{
	CarriedItem = Item;
	if (Item) SetCurrentTool(ELakesideTool::Hand);
	OnToolChanged.Broadcast(CurrentTool, GetToolDetailText());
	UpdateMovementSpeedForCarry();
}

void ALakesideCharacter::UpdateMovementSpeedForCarry()
{
	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	if (!MoveComp)
	{
		return;
	}
	if (CarriedItem.IsValid())
	{
		MoveComp->MaxWalkSpeed = WalkSpeed * 0.68f;
		return;
	}
	MoveComp->MaxWalkSpeed = bIsSprinting ? SprintSpeed : WalkSpeed;
}

void ALakesideCharacter::TriggerCameraKick(float PitchDegrees, float DurationSeconds)
{
	CameraKickPitch = FMath::Clamp(PitchDegrees, -1.6f, 1.6f);
	CameraKickDuration = FMath::Clamp(DurationSeconds, 0.06f, 0.18f);
	CameraKickRemaining = CameraKickDuration;
}

void ALakesideCharacter::UpdateCameraKick(float DeltaTime)
{
	if (!Controller)
	{
		return;
	}
	if (CameraKickRemaining <= 0.0f)
	{
		if (!FMath::IsNearlyZero(CameraKickApplied))
		{
			AddControllerPitchInput(-CameraKickApplied);
			CameraKickApplied = 0.0f;
		}
		return;
	}

	CameraKickRemaining = FMath::Max(0.0f, CameraKickRemaining - DeltaTime);
	const float T = 1.0f - (CameraKickRemaining / FMath::Max(0.01f, CameraKickDuration));
	const float Desired = FMath::Sin(T * PI) * CameraKickPitch;
	const float Delta = Desired - CameraKickApplied;
	CameraKickApplied = Desired;
	AddControllerPitchInput(Delta);
}

void ALakesideCharacter::HandlePrimaryStart()
{
	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD()); HUD && HUD->IsOpeningIntroVisible())
		{
			HUD->AdvanceOpeningIntro();
			return;
		}
	}

	if (DeviceOpen()) return;
	if (!bMouseCaptured)
	{
		// First click after Esc-release only recaptures the mouse; it does not fire tools.
		SetMouseCaptured(true);
		return;
	}
	if (bOpeningIntroLocked || CurrentSeat.IsValid())
	{
		return;
	}
	if (ALakesideTrashActor* Trash = HeldTrash.Get())
	{
		Trash->ThrowFromCamera(this);
		return;
	}
	if (CurrentTool == ELakesideTool::Furniture && PlacementComponent)
	{
		PlacementComponent->TryPlaceCurrentItem();
		return;
	}
	if (CurrentTool == ELakesideTool::Hammer)
	{
		if (!FirstPersonCamera || !GetWorld())
		{
			return;
		}
		if (HammerCooldown > 0.0f)
		{
			// Still cooling down (e.g. the second half of a same-frame double
			// click): ignore this click and let the pending swing land at its peak.
			return;
		}
		if (bHammerStrikePending)
		{
			// Cooldown expired yet the previous swing never peaked (frame hitch).
			// Settle that blow now so it is neither lost nor counted twice.
			ExecutePendingHammerStrike();
		}
		HammerCooldown = GetHammerCooldownSeconds();
		ToolSwingPhase = 1.0f;
		bHammerStrikePending = true;
		return;
	}
	bPrimaryHeld = true;
}

void ALakesideCharacter::HandlePrimaryEnd()
{
	const bool bWasRolling = bPrimaryHeld && CurrentTool == ELakesideTool::Roller;
	bPrimaryHeld = false;
	if (bWasRolling)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Reno->FlushWallPaintSave();
			}
		}
	}
}

void ALakesideCharacter::CancelPendingHammerStrike()
{
	bHammerStrikePending = false;
}

void ALakesideCharacter::ExecutePendingHammerStrike()
{
	bHammerStrikePending = false;
	if (CurrentTool != ELakesideTool::Hammer || DeviceOpen() || bOpeningIntroLocked || CurrentSeat.IsValid() || !FirstPersonCamera || !GetWorld())
	{
		return;
	}
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideHammer), false, this);
	const FVector Start = FirstPersonCamera->GetComponentLocation();
	const FVector End = Start + FirstPersonCamera->GetForwardVector() * 290.0f;
	if (GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
	{
		if (ALakesideRepairSpotActor* Spot = Cast<ALakesideRepairSpotActor>(Hit.GetActor()))
		{
			Spot->StrikeAtWorldPoint(this, Hit.ImpactPoint, Hit.ImpactNormal);
		}
	}
}

void ALakesideCharacter::HandleToolHand() { if (!DeviceOpen() && !bOpeningIntroLocked && !CurrentSeat.IsValid()) SetCurrentTool(ELakesideTool::Hand); }
void ALakesideCharacter::HandleToolMop() { if (!DeviceOpen() && !bOpeningIntroLocked && !CurrentSeat.IsValid()) SetCurrentTool(ELakesideTool::Mop); }
void ALakesideCharacter::HandleToolHammer() { if (!DeviceOpen() && !bOpeningIntroLocked && !CurrentSeat.IsValid()) SetCurrentTool(ELakesideTool::Hammer); }
void ALakesideCharacter::HandleToolRoller() { if (!DeviceOpen() && !bOpeningIntroLocked && !CurrentSeat.IsValid()) SetCurrentTool(ELakesideTool::Roller); }
void ALakesideCharacter::HandleToolFurniture()
{
	if (DeviceOpen()) return;
	if (bOpeningIntroLocked || CurrentSeat.IsValid())
	{
		return;
	}
	SetCurrentTool(CurrentTool == ELakesideTool::Furniture ? ELakesideTool::Hand : ELakesideTool::Furniture);
}

void ALakesideCharacter::HandleCyclePaint()
{
	if (DeviceOpen()) return;
	if (bOpeningIntroLocked || CurrentSeat.IsValid())
	{
		return;
	}
	CyclePaintColor();
}

void ALakesideCharacter::HandleRotateLeft()
{
	if (DeviceOpen()) return;
	if (!bOpeningIntroLocked && !CurrentSeat.IsValid() && CurrentTool == ELakesideTool::Furniture && PlacementComponent)
	{
		PlacementComponent->RotatePreview(bIsSprinting ? -15.0f : -45.0f);
	}
}

void ALakesideCharacter::HandleRotateRight()
{
	if (DeviceOpen()) return;
	if (!bOpeningIntroLocked && !CurrentSeat.IsValid() && CurrentTool == ELakesideTool::Furniture && PlacementComponent)
	{
		PlacementComponent->RotatePreview(bIsSprinting ? 15.0f : 45.0f);
	}
}

void ALakesideCharacter::HandleCycleFurniture()
{
	if (DeviceOpen())
	{
		auto* PC = Cast<APlayerController>(GetController());
		if (auto* HUD = PC ? Cast<ALakesideHUD>(PC->GetHUD()) : nullptr) HUD->SwitchList();
		return;
	}
	if (!bOpeningIntroLocked && !CurrentSeat.IsValid() && CurrentTool == ELakesideTool::Furniture && PlacementComponent)
	{
		PlacementComponent->CycleItem(1);
		OnToolChanged.Broadcast(CurrentTool, GetToolDetailText());
	}
}

void ALakesideCharacter::HandleUndoFurniture()
{
	if (DeviceOpen()) return;
	if (!bOpeningIntroLocked && !CurrentSeat.IsValid() && PlacementComponent)
	{
		PlacementComponent->UndoLastPlacement();
	}
}

void ALakesideCharacter::HandleRemoveFurniture()
{
	if (DeviceOpen()) return;
	if (bOpeningIntroLocked || CurrentSeat.IsValid() || !FirstPersonCamera || !GetWorld() || !PlacementComponent)
	{
		return;
	}
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideRemoveFurniture), false, this);
	const FVector Start = FirstPersonCamera->GetComponentLocation();
	const FVector End = Start + FirstPersonCamera->GetForwardVector() * 340.0f;
	if (GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
	{
		if (ALakesidePlacedFurnitureActor* Placed = Cast<ALakesidePlacedFurnitureActor>(Hit.GetActor()))
		{
			PlacementComponent->RemoveFurniture(Placed);
		}
	}
}

void ALakesideCharacter::UpdateToolAction(float DeltaTime)
{
	if (DeviceOpen())
	{
		CancelPendingHammerStrike();
		HandlePrimaryEnd();
		return;
	}
	if (HammerCooldown > 0.0f)
	{
		HammerCooldown = FMath::Max(0.0f, HammerCooldown - DeltaTime);
	}
	if (!bPrimaryHeld || bOpeningIntroLocked || CurrentSeat.IsValid() || !FirstPersonCamera || !GetWorld())
	{
		return;
	}

	const FVector Start = FirstPersonCamera->GetComponentLocation();
	const FVector End = Start + FirstPersonCamera->GetForwardVector() * 300.0f;
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideToolAction), false, this);

	if (CurrentTool == ELakesideTool::Mop)
	{
		ToolSwingPhase += DeltaTime * 11.0f;
		if (GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
		{
			if (ALakesideDirtActor* Dirt = Cast<ALakesideDirtActor>(Hit.GetActor()))
			{
				Dirt->ScrubAtWorldPoint(DeltaTime, GetToolSpeedMultiplier(), Hit.ImpactPoint, Hit.ImpactNormal);
				if (UWorld* World = GetWorld())
				{
					if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
					{
						Audio->PlayScrubTick(Hit.ImpactPoint);
					}
				}
			}
		}
	}
	else if (CurrentTool == ELakesideTool::Roller)
	{
		ToolSwingPhase += DeltaTime * 9.0f;
		if (GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
		{
			if (ALakesidePaintWallActor* Wall = Cast<ALakesidePaintWallActor>(Hit.GetActor()))
			{
				Wall->PaintAtWorldPoint(Hit.ImpactPoint, GetCurrentPaintColor(), DeltaTime);
				if (UWorld* World = GetWorld())
				{
					if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
					{
						Audio->PlayPaintTick(Hit.ImpactPoint);
					}
				}
			}
		}
	}
}

void ALakesideCharacter::RefreshToolVisualGeometry()
{
	if (!ToolVisualPivot || !ToolHandleMesh || !ToolHeadMesh || !ToolFrameMesh)
	{
		return;
	}

	const bool bShowTool = (CurrentTool == ELakesideTool::Mop || CurrentTool == ELakesideTool::Hammer || CurrentTool == ELakesideTool::Roller);
	ToolVisualPivot->SetVisibility(bShowTool, true);
	if (!bShowTool)
	{
		return;
	}

	// Imported Fab meshes retain their authored material slots. The two mop parts
	// share the original scene origin and must receive the same transform.
	const bool bMop = CurrentTool == ELakesideTool::Mop;
	const bool bHammer = CurrentTool == ELakesideTool::Hammer;
	const TCHAR* Path = bMop ? TEXT("/Game/Fab/LakeTools/Mop/Mop/StaticMeshes/Object_6.Object_6")
		: bHammer ? TEXT("/Game/Fab/LakeTools/Hammer/Hammer/StaticMeshes/Hammer.Hammer")
		: TEXT("/Game/Fab/LakeTools/Roller/Roller/StaticMeshes/Roller.Roller");
	UStaticMesh* Body = LoadObject<UStaticMesh>(nullptr, Path, nullptr, LOAD_NoWarn);
	UStaticMesh* Pad = bMop ? LoadObject<UStaticMesh>(nullptr, TEXT("/Game/Fab/LakeTools/Mop/Mop/StaticMeshes/Object_4.Object_4"), nullptr, LOAD_NoWarn) : nullptr;
	if (Body && (!bMop || Pad))
	{
		// Roller pose keeps the whole Fab mesh (grip tip at the pivot origin,
		// drum centre at local (-1, 0, 27.95)) inside the first-person view.
		const FTransform Pose = bMop ? FTransform(FRotator(-49,180,0), FVector(56,-9,-22), FVector(.68))
			: bHammer ? FTransform(FRotator(0,-32,-90), FVector(0,0,3))
			: FTransform(FRotator(-2.3218f, 79.4874f, -75.5749f), FVector(6.0f, 2.0f, 9.0f), FVector(0.82f));
		ToolHandleMesh->EmptyOverrideMaterials();
		ToolHandleMesh->SetStaticMesh(Body);
		ToolHandleMesh->SetRelativeTransform(Pose);
		ToolFrameMesh->SetVisibility(false);
		ToolHeadMesh->SetVisibility(bMop || CurrentTool == ELakesideTool::Roller);
		ToolHeadMesh->EmptyOverrideMaterials();
		if (bMop)
		{
			ToolHeadMesh->SetStaticMesh(Pad);
			ToolHeadMesh->SetRelativeTransform(Pose);
		}
		else if (CurrentTool == ELakesideTool::Roller)
		{
			if (UStaticMesh* Cylinder = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder")))
			{
				ToolHeadMesh->SetStaticMesh(Cylinder);
				// Sleeve centred on the Fab drum centre with its axis along the drum.
				ToolHeadMesh->SetRelativeLocation(FVector(27.677f, -2.621f, 14.728f));
				ToolHeadMesh->SetRelativeRotation(FRotator(0.0f, 169.4874f, -92.3218f));
				ToolHeadMesh->SetRelativeScale3D(FVector(0.056f, 0.056f, 0.175f));
				if (ToolHeadMID)
				{
					ToolHeadMesh->SetMaterial(0, ToolHeadMID);
					ToolHeadMID->SetVectorParameterValue(TEXT("Color"), GetCurrentPaintColor());
					ToolHeadMID->SetScalarParameterValue(TEXT("Roughness"), 0.62f);
				}
			}
			else
			{
				ToolHeadMesh->SetVisibility(false);
				ToolHeadMesh->SetStaticMesh(nullptr);
				ToolHeadMesh->EmptyOverrideMaterials();
			}
		}
		return;
	}
	UStaticMesh* Cylinder = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	ToolHandleMesh->SetStaticMesh(Cylinder);
	ToolHeadMesh->SetStaticMesh(Cylinder);
	ToolFrameMesh->SetStaticMesh(Cylinder);
	ToolFrameMesh->SetVisibility(CurrentTool == ELakesideTool::Roller);
	ToolHeadMesh->SetVisibility(CurrentTool == ELakesideTool::Mop || CurrentTool == ELakesideTool::Roller);
	ToolHandleMesh->SetMaterial(0,ToolHandleMID);
	ToolFrameMesh->SetMaterial(0,ToolHandleMID);
	ToolHeadMesh->SetMaterial(0,ToolHeadMID);
	if (CurrentTool == ELakesideTool::Mop)
	{
		ToolHandleMesh->SetRelativeLocation(FVector(0.0f, 0.0f, 0.0f));
		ToolHandleMesh->SetRelativeRotation(FRotator(-22.0f, 0.0f, 0.0f));
		ToolHandleMesh->SetRelativeScale3D(FVector(0.032f, 0.032f, 0.56f));
		ToolHeadMesh->SetRelativeLocation(FVector(10.0f, 0.0f, -24.0f));
		ToolHeadMesh->SetRelativeRotation(FRotator(0.0f, 0.0f, 90.0f));
		ToolHeadMesh->SetRelativeScale3D(FVector(0.09f, 0.09f, 0.28f));
		if (ToolHandleMID) { ToolHandleMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.58f, 0.42f, 0.24f, 1.0f)); }
		if (ToolHeadMID) { ToolHeadMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.86f, 0.85f, 0.80f, 1.0f)); }
	}
	else if (CurrentTool == ELakesideTool::Hammer)
	{
		ToolHandleMesh->SetRelativeLocation(FVector(0.0f, 0.0f, -2.0f));
		ToolHandleMesh->SetRelativeRotation(FRotator(-10.0f, 0.0f, 0.0f));
		ToolHandleMesh->SetRelativeScale3D(FVector(0.032f, 0.032f, 0.32f));
		ToolHeadMesh->SetRelativeLocation(FVector(2.0f, 0.0f, 14.0f));
		ToolHeadMesh->SetRelativeRotation(FRotator(90.0f, 0.0f, 0.0f));
		ToolHeadMesh->SetRelativeScale3D(FVector(0.065f, 0.065f, 0.16f));
		if (ToolHandleMID) { ToolHandleMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.46f, 0.30f, 0.16f, 1.0f)); }
		if (ToolHeadMID) { ToolHeadMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.28f, 0.30f, 0.32f, 1.0f)); }
	}
	else if (CurrentTool == ELakesideTool::Roller)
	{
		// Fallback mirrors the Fab layout so a missing asset never leaves a bare cylinder.
		ToolHandleMesh->SetRelativeLocation(FVector(11.475f, 1.045f, 10.43f));
		ToolHandleMesh->SetRelativeRotation(FRotator(0.0f, 80.1055f, -75.5707f));
		ToolHandleMesh->SetRelativeScale3D(FVector(0.022f, 0.022f, 0.1148f));
		ToolFrameMesh->SetRelativeLocation(FVector(23.135f, 3.165f, 13.11f));
		ToolFrameMesh->SetRelativeRotation(FRotator(0.0f, 116.4352f, -79.7422f));
		ToolFrameMesh->SetRelativeScale3D(FVector(0.008f, 0.008f, 0.1404f));
		ToolHeadMesh->SetRelativeLocation(FVector(27.677f, -2.621f, 14.728f));
		ToolHeadMesh->SetRelativeRotation(FRotator(0.0f, 169.4874f, -92.3218f));
		ToolHeadMesh->SetRelativeScale3D(FVector(0.056f, 0.056f, 0.175f));
		if (ToolHandleMID) { ToolHandleMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.18f, 0.19f, 0.20f, 1.0f)); }
		if (ToolHeadMID) { ToolHeadMID->SetVectorParameterValue(TEXT("Color"), GetCurrentPaintColor()); }
	}
}

void ALakesideCharacter::UpdateToolVisuals(float DeltaTime)
{
	if (!ToolVisualPivot)
	{
		return;
	}

	if (CurrentTool == ELakesideTool::Hammer)
	{
		if (ToolSwingPhase > 0.0f)
		{
			const float PreviousPhase = ToolSwingPhase;
			ToolSwingPhase = FMath::Max(0.0f, ToolSwingPhase - DeltaTime * 5.2f);
			const float Swing = FMath::Sin(ToolSwingPhase * PI);
			ToolVisualPivot->SetRelativeRotation(FRotator(-Swing * 38.0f, 0.0f, 0.0f));
			ToolVisualPivot->SetRelativeLocation(FVector(42.0f + Swing * 6.0f, 22.0f, -26.0f - Swing * 4.0f));
			if (bHammerStrikePending && PreviousPhase > 0.5f && ToolSwingPhase <= 0.5f)
			{
				ExecutePendingHammerStrike();
			}
		}
		else
		{
			bHammerStrikePending = false;
			ToolVisualPivot->SetRelativeRotation(FMath::RInterpTo(ToolVisualPivot->GetRelativeRotation(), FRotator::ZeroRotator, DeltaTime, 12.0f));
			ToolVisualPivot->SetRelativeLocation(FMath::VInterpTo(ToolVisualPivot->GetRelativeLocation(), FVector(42.0f, 22.0f, -26.0f), DeltaTime, 12.0f));
		}
		return;
	}

	if (CurrentTool == ELakesideTool::Mop && bPrimaryHeld)
	{
		const float Sway = FMath::Sin(ToolSwingPhase);
		ToolVisualPivot->SetRelativeLocation(FVector(42.0f + FMath::Cos(ToolSwingPhase) * 4.0f, 22.0f + Sway * 10.0f, -26.0f));
		ToolVisualPivot->SetRelativeRotation(FRotator(0.0f, Sway * 8.0f, Sway * 5.0f));
		return;
	}

	if (CurrentTool == ELakesideTool::Roller && bPrimaryHeld)
	{
		const float Roll = FMath::Sin(ToolSwingPhase);
		ToolVisualPivot->SetRelativeLocation(FVector(44.0f, 22.0f, -24.0f + Roll * 8.0f));
		ToolVisualPivot->SetRelativeRotation(FRotator(Roll * 10.0f, 0.0f, 0.0f));
		return;
	}

	ToolVisualPivot->SetRelativeLocation(FMath::VInterpTo(ToolVisualPivot->GetRelativeLocation(), FVector(42.0f, 22.0f, -26.0f), DeltaTime, 10.0f));
	ToolVisualPivot->SetRelativeRotation(FMath::RInterpTo(ToolVisualPivot->GetRelativeRotation(), FRotator::ZeroRotator, DeltaTime, 10.0f));
}

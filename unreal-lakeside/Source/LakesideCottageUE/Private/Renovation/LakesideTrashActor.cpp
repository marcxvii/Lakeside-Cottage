#include "Renovation/LakesideTrashActor.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesideTrashActor::ALakesideTrashActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	TrashMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("TrashMesh"));
	SetRootComponent(TrashMesh);
	TrashMesh->SetMobility(EComponentMobility::Movable);
	TrashMesh->SetCollisionProfileName(TEXT("BlockAllDynamic"));
	TrashMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
	TrashMesh->SetGenerateOverlapEvents(true);
	TrashMesh->SetSimulatePhysics(false);

	ItemLabel = FText::FromString(TEXT("废弃纸箱"));
}

void ALakesideTrashActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	ApplyDefaultAppearance();
}

void ALakesideTrashActor::BeginPlay()
{
	Super::BeginPlay();
	ApplyUpgradedVisuals();
	ApplyDefaultAppearance();
	InitialTransform = GetActorTransform();

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterTrash(this);
		}
	}
}

void ALakesideTrashActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterTrash(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

void ALakesideTrashActor::ApplyDefaultAppearance()
{
	if (!TrashMesh)
	{
		return;
	}
	if (!TrashMesh->GetStaticMesh())
	{
		if (UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")))
		{
			TrashMesh->SetStaticMesh(Cube);
		}
	}
	TrashMesh->SetWorldScale3D(BaseScale);
	if (!bPreserveMeshMaterials)
	{
		if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial())
		{
			if (UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, this))
			{
				MID->SetVectorParameterValue(TEXT("Color"), TrashColor);
				MID->SetScalarParameterValue(TEXT("Roughness"), 0.80f);
				TrashMesh->SetMaterial(0, MID);
			}
		}
	}
}

void ALakesideTrashActor::ApplyUpgradedVisuals()
{
	if (!TrashMesh)
	{
		return;
	}

	FString TargetPath = VisualMeshPath;
	FVector TargetScale = BaseScale;
	bool bPreserveMats = bPreserveMeshMaterials;

	if (TargetPath.IsEmpty())
	{
		if (ActorHasTag(TEXT("M2_Trash_Box1")))
		{
			TargetPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Cardboard_Box_Open_1.Cardboard_Box_Open_1");
			TargetScale = FVector(0.50f, 0.50f, 0.50f);
			bPreserveMats = true;
		}
		else if (ActorHasTag(TEXT("M2_Trash_Box2")))
		{
			TargetPath = TEXT("/Game/Modular_Rural_Cabin/Meshes/Props/Wooden_Crate_1.Wooden_Crate_1");
			TargetScale = FVector(0.82f, 0.82f, 0.82f);
			bPreserveMats = true;
		}
		else if (ActorHasTag(TEXT("M2_Trash_Bag")))
		{
			TargetPath = TEXT("/Game/Meshes/SM_TrashBag_Tied.SM_TrashBag_Tied");
			TargetScale = FVector(1.0f, 1.0f, 1.0f);
			bPreserveMats = true;
		}
	}

	if (TargetPath.IsEmpty())
	{
		return;
	}

	UStaticMesh* NewMesh = LoadObject<UStaticMesh>(nullptr, *TargetPath);
	if (!NewMesh)
	{
		// Graceful fallback to basic shape if optional local Fab pack is absent.
		return;
	}

	UStaticMesh* PrevMesh = TrashMesh->GetStaticMesh();
	if (!PrevMesh)
	{
		PrevMesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
	const float OldMinZ = PrevMesh ? (PrevMesh->GetBoundingBox().Min.Z * TrashMesh->GetComponentScale().Z) : 0.0f;
	const float FloorZ = GetActorLocation().Z + OldMinZ;

	TrashMesh->SetStaticMesh(NewMesh);
	TrashMesh->EmptyOverrideMaterials();
	BaseScale = TargetScale;
	TrashMesh->SetWorldScale3D(BaseScale);
	bPreserveMeshMaterials = bPreserveMats;

	const FBox NewBox = NewMesh->GetBoundingBox();
	const float NewMinZ = NewBox.Min.Z * BaseScale.Z;
	const float NewCenterZ = ((NewBox.Min.Z + NewBox.Max.Z) * 0.5f) * BaseScale.Z;
	HeldVerticalOffset = 22.0f + NewCenterZ;

	FVector Loc = GetActorLocation();
	Loc.Z = FloorZ - NewMinZ;
	SetActorLocation(Loc, false, nullptr, ETeleportType::TeleportPhysics);
}

void ALakesideTrashActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (bIsDepositing)
	{
		DepositAlpha = FMath::Min(1.0f, DepositAlpha + DeltaTime * 3.8f);
		const float Smooth = FMath::InterpEaseOut(0.0f, 1.0f, DepositAlpha, 2.0f);
		const FVector Loc = FMath::Lerp(DepositStartLoc, DepositTargetLoc, Smooth) + FVector(0.0f, 0.0f, FMath::Sin(Smooth * PI) * 28.0f);
		SetActorLocation(Loc, false, nullptr, ETeleportType::TeleportPhysics);
		SetActorScale3D(BaseScale * FMath::Max(0.02f, 1.0f - Smooth));

		if (DepositAlpha >= 1.0f)
		{
			bIsDepositing = false;
			bIsCleared = true;
			SetActorHiddenInGame(true);
			SetActorEnableCollision(false);
			SetActorTickEnabled(false);

			if (UWorld* World = GetWorld())
			{
				if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
				{
					Sub->SpawnBurstParticles(DepositTargetLoc, FVector::UpVector, FLinearColor(0.86f, 0.80f, 0.62f, 1.0f), 6, 150.0f, 2.6f);
					Sub->NotifyTrashCleared(this);
				}
			}
		}
		return;
	}

	if (bIsHeld)
	{
		ALakesideCharacter* Char = HoldingCharacter.Get();
		if (!IsValid(Char) || !Char->GetFirstPersonCamera())
		{
			ResetTrashState();
			return;
		}
		HeldBobTime += DeltaTime * 2.2f;
		const UCameraComponent* Cam = Char->GetFirstPersonCamera();
		const FVector TargetLoc = Cam->GetComponentLocation()
			+ Cam->GetForwardVector() * 88.0f
			+ Cam->GetRightVector() * 24.0f
			- Cam->GetUpVector() * (HeldVerticalOffset + FMath::Sin(HeldBobTime) * 1.4f);
		SetActorLocation(FMath::VInterpTo(GetActorLocation(), TargetLoc, DeltaTime, 16.0f));
		SetActorRotation(FMath::RInterpTo(GetActorRotation(), Cam->GetComponentRotation() + FRotator(8.0f, 20.0f, 0.0f), DeltaTime, 12.0f));
		return;
	}

	if (bIsThrown)
	{
		ThrownElapsed += DeltaTime;
		const float Speed = TrashMesh ? TrashMesh->GetPhysicsLinearVelocity().Size() : 0.0f;
		const bool bOutOfBounds = GetActorLocation().Z < -300.0f;
		const bool bSettledMissed = ThrownElapsed > 1.45f && Speed < 22.0f;
		const bool bTimeout = ThrownElapsed > 3.2f;
		if (bManualDrop && bSettledMissed && !bOutOfBounds)
		{
			bIsThrown = false;
			SetActorTickEnabled(false);
			return;
		}

		if (bOutOfBounds || bSettledMissed || bTimeout)
		{
			ReturnToHand();
		}
		return;
	}

	SetActorTickEnabled(false);
}

FText ALakesideTrashActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsCleared || bIsDepositing)
	{
		return FText::GetEmpty();
	}
	if (bIsHeld)
	{
		return FText::FromString(TEXT("点击左键投进筐里，按 E 放下"));
	}
	return FText::Format(FText::FromString(TEXT("E 拾取{0}")), ItemLabel);
}

bool ALakesideTrashActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsCleared || bIsDepositing || !IsValid(Interactor))
	{
		return false;
	}
	if (Interactor->GetHeldTrash() && Interactor->GetHeldTrash() != this)
	{
		return false;
	}
	return !Interactor->GetCarriedItem();
}

void ALakesideTrashActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor))
	{
		return;
	}
	if (bIsHeld)
	{
		Drop();
	}
	else
	{
		Grab(Interactor);
	}
}

void ALakesideTrashActor::Grab(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor) || bIsCleared || bIsDepositing ||
		(Interactor->GetHeldTrash() && Interactor->GetHeldTrash() != this) || Interactor->GetCarriedItem())
	{
		return;
	}
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayTrashGrab(GetActorLocation());
		}
	}
	bIsHeld = true;
	bIsThrown = false;
	ThrownElapsed = 0.0f;
	HeldBobTime = 0.0f;
	HoldingCharacter = Interactor;

	if (TrashMesh)
	{
		TrashMesh->SetSimulatePhysics(false);
		TrashMesh->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
		TrashMesh->SetCollisionResponseToAllChannels(ECR_Ignore);
		TrashMesh->SetCollisionResponseToChannel(ECC_Visibility, ECR_Ignore);
	}

	Interactor->SetHeldTrash(this);
	SetActorTickEnabled(true);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->EmitToast(FText::FromString(TEXT("左键抛进废料筐，偏了会自动回手")), 2.6f);
		}
	}
}

void ALakesideTrashActor::Drop(const FVector& Impulse)
{
	if (!bIsHeld) return;
	bManualDrop = true;
	if (ALakesideCharacter* Char = HoldingCharacter.Get())
	{
		if (Char->GetHeldTrash() == this)
		{
			Char->SetHeldTrash(nullptr);
		}
	}
	bIsHeld = false;
	bIsThrown = true;
	ThrownElapsed = 0.0f;
	if (TrashMesh)
	{
		TrashMesh->SetCollisionProfileName(TEXT("BlockAllDynamic"));
		TrashMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
		TrashMesh->SetGenerateOverlapEvents(true);
		TrashMesh->SetSimulatePhysics(true);
		if (!Impulse.IsNearlyZero())
		{
			TrashMesh->AddImpulse(Impulse, NAME_None, true);
		}
	}
	SetActorTickEnabled(true);
}

void ALakesideTrashActor::ThrowFromCamera(ALakesideCharacter* Interactor, float ThrowSpeed)
{
	if (!IsValid(Interactor) || !bIsHeld)
	{
		return;
	}
	UCameraComponent* Cam = Interactor->GetFirstPersonCamera();
	if (!Cam)
	{
		return;
	}

	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayTrashThrow(GetActorLocation());
		}
	}
	HoldingCharacter = Interactor;
	bManualDrop = false;
	Interactor->SetHeldTrash(nullptr);
	bIsHeld = false;
	bIsThrown = true;
	ThrownElapsed = 0.0f;

	if (TrashMesh)
	{
		const FVector CamLoc = Cam->GetComponentLocation();
		FVector SpawnLoc = CamLoc + Cam->GetForwardVector() * 68.0f;
		if (UWorld* World = GetWorld())
		{
			FHitResult WallHit;
			FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideTrashThrow), false, this);
			Params.AddIgnoredActor(Interactor);
			if (World->LineTraceSingleByChannel(WallHit, CamLoc, SpawnLoc, ECC_Visibility, Params))
			{
				SpawnLoc = WallHit.ImpactPoint - Cam->GetForwardVector() * 18.0f;
			}
		}
		SetActorLocation(SpawnLoc, false, nullptr, ETeleportType::TeleportPhysics);
		TrashMesh->SetCollisionProfileName(TEXT("BlockAllDynamic"));
		TrashMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
		TrashMesh->SetGenerateOverlapEvents(true);
		TrashMesh->SetSimulatePhysics(true);
		const FVector Vel = (Cam->GetForwardVector() + FVector(0.0f, 0.0f, 0.24f)).GetSafeNormal() * ThrowSpeed;
		TrashMesh->SetPhysicsLinearVelocity(Vel);
		TrashMesh->SetPhysicsAngularVelocityInDegrees(FVector(FMath::FRandRange(-140.0f, 140.0f), FMath::FRandRange(-140.0f, 140.0f), 0.0f));
	}
	SetActorTickEnabled(true);
}

void ALakesideTrashActor::ReturnToHand()
{
	ALakesideCharacter* Char = HoldingCharacter.Get();
	if (bIsCleared || bIsDepositing) return;
	// Recover without taking away a tool or replacing another held item.
	if (!IsValid(Char) || Char->GetHeldTrash() || Char->GetCarriedItem() ||
		Char->GetCurrentTool() != ELakesideTool::Hand)
	{
		ResetTrashState();
		return;
	}
	Grab(Char);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->EmitToast(FText::FromString(TEXT("没投进筐，已回到手边")), 2.0f);
		}
	}
}

void ALakesideTrashActor::DepositIntoBin(const FVector& BinTargetLocation)
{
	if (bIsCleared || bIsDepositing)
	{
		return;
	}
	if (ALakesideCharacter* Char = HoldingCharacter.Get())
	{
		if (Char->GetHeldTrash() == this)
		{
			Char->SetHeldTrash(nullptr);
		}
	}
	bIsHeld = false;
	bIsThrown = false;
	bIsDepositing = true;
	DepositAlpha = 0.0f;
	DepositStartLoc = GetActorLocation();
	DepositTargetLoc = BinTargetLocation;

	if (TrashMesh)
	{
		TrashMesh->SetSimulatePhysics(false);
		TrashMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	SetActorTickEnabled(true);
}

void ALakesideTrashActor::SetClearedInstant()
{
	if (bIsCleared)
	{
		return;
	}
	if (ALakesideCharacter* Char = HoldingCharacter.Get())
	{
		if (Char->GetHeldTrash() == this)
		{
			Char->SetHeldTrash(nullptr);
		}
	}
	bIsHeld = false;
	bIsThrown = false;
	bIsDepositing = false;
	bIsCleared = true;
	SetActorHiddenInGame(true);
	SetActorEnableCollision(false);
	if (TrashMesh)
	{
		TrashMesh->SetSimulatePhysics(false);
		TrashMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	SetActorTickEnabled(false);
}

void ALakesideTrashActor::ResetTrashState()
{
	if (ALakesideCharacter* Char = HoldingCharacter.Get())
	{
		if (Char->GetHeldTrash() == this)
		{
			Char->SetHeldTrash(nullptr);
		}
	}
	bIsHeld = false;
	bIsThrown = false;
	bIsDepositing = false;
	bIsCleared = false;
	HoldingCharacter.Reset();
	bManualDrop = false;
	ThrownElapsed = 0.0f;
	DepositAlpha = 0.0f;
	SetActorHiddenInGame(false);
	SetActorEnableCollision(true);
	SetActorTransform(InitialTransform, false, nullptr, ETeleportType::TeleportPhysics);
	SetActorScale3D(BaseScale);
	if (TrashMesh)
	{
		TrashMesh->SetSimulatePhysics(false);
		TrashMesh->SetCollisionProfileName(TEXT("BlockAllDynamic"));
		TrashMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
		TrashMesh->SetGenerateOverlapEvents(true);
	}
	SetActorTickEnabled(false);
}

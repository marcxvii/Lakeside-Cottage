#include "Renovation/LakesideCarryItemActor.h"
#include "Camera/CameraComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideInstallSlotActor.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesideCarryItemActor::ALakesideCarryItemActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	ItemMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ItemMesh"));
	ItemMesh->SetupAttachment(SceneRoot);
	ItemMesh->SetRelativeLocation(FVector(0.0f, 0.0f, 23.0f));
	ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));

	ItemLabel = FText::FromString(TEXT("柴火木架"));
}

void ALakesideCarryItemActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	if (ItemMesh)
	{
		if (!ItemMesh->GetStaticMesh())
		{
			if (UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")))
			{
				ItemMesh->SetStaticMesh(Cube);
			}
		}
		ItemMesh->SetRelativeScale3D(ItemScale);
		ItemMesh->SetRelativeLocation(FVector(0.0f, 0.0f, ItemScale.Z * 50.0f));

		if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial())
		{
			if (UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, this))
			{
				MID->SetVectorParameterValue(TEXT("Color"), ItemColor);
				ItemMesh->SetMaterial(0, MID);
			}
		}
	}
}

void ALakesideCarryItemActor::BeginPlay()
{
	Super::BeginPlay();
	InitialTransform = GetActorTransform();
	OnConstruction(InitialTransform);
}

void ALakesideCarryItemActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (bBouncing)
	{
		BounceTimer += DeltaTime;
		const float T = FMath::Clamp(BounceTimer / 0.24f, 0.0f, 1.0f);
		const float Squash = FMath::Sin(T * PI) * 0.09f;
		ItemMesh->SetRelativeScale3D(FVector(ItemScale.X + Squash * 0.5f, ItemScale.Y + Squash * 0.5f, ItemScale.Z - Squash));
		if (T >= 1.0f)
		{
			ItemMesh->SetRelativeScale3D(ItemScale);
			bBouncing = false;
			SetActorTickEnabled(false);
		}
		return;
	}

	if (!bIsCarried)
	{
		SetActorTickEnabled(false);
		return;
	}

	ALakesideCharacter* Char = CarryingCharacter.Get();
	if (!IsValid(Char) || !Char->GetFirstPersonCamera())
	{
		PutDown(GetActorLocation(), GetActorRotation());
		return;
	}

	const UCameraComponent* Cam = Char->GetFirstPersonCamera();
	const FVector TargetLoc = Cam->GetComponentLocation() + Cam->GetForwardVector() * 108.0f - FVector(0.0f, 0.0f, 38.0f);
	const FRotator TargetRot(0.0f, Cam->GetComponentRotation().Yaw, 0.0f);
	SetActorLocation(FMath::VInterpTo(GetActorLocation(), TargetLoc, DeltaTime, 12.0f));
	SetActorRotation(FMath::RInterpTo(GetActorRotation(), TargetRot, DeltaTime, 10.0f));
}

FText ALakesideCarryItemActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsInstalled)
	{
		return FText::GetEmpty();
	}
	if (bIsCarried)
	{
		return FText::FromString(TEXT("E 放下"));
	}
	return FText::Format(FText::FromString(TEXT("E 搬起{0}")), ItemLabel);
}

bool ALakesideCarryItemActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsInstalled || !IsValid(Interactor))
	{
		return false;
	}
	if (Interactor->GetHeldTrash())
	{
		return false;
	}
	return !Interactor->GetCarriedItem() || Interactor->GetCarriedItem() == this;
}

void ALakesideCarryItemActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor))
	{
		return;
	}
	if (bIsCarried)
	{
		const FVector Forward = Interactor->GetActorForwardVector();
		FVector DropLoc = Interactor->GetActorLocation() + Forward * 105.0f;
		DropLoc.Z = InitialTransform.GetLocation().Z;
		PutDown(DropLoc, FRotator(0.0f, Interactor->GetActorRotation().Yaw, 0.0f));
	}
	else
	{
		PickUp(Interactor);
	}
}

void ALakesideCarryItemActor::PickUp(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor) || bIsInstalled)
	{
		return;
	}
	bIsCarried = true;
	bBouncing = false;
	BounceTimer = 0.0f;
	CarryingCharacter = Interactor;
	Interactor->SetCarriedItem(this);

	if (ItemMesh)
	{
		ItemMesh->SetRelativeScale3D(ItemScale);
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	SetActorTickEnabled(true);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->EmitToast(FText::FromString(TEXT("搬到壁炉旁的安装位按 E 放下")), 2.8f);
		}
	}
}

void ALakesideCarryItemActor::PutDown(const FVector& WorldLocation, const FRotator& WorldRotation)
{
	ALakesideCharacter* Char = CarryingCharacter.Get();
	if (Char && Char->GetCarriedItem() == this)
	{
		Char->SetCarriedItem(nullptr);
	}
	bIsCarried = false;

	FVector SafeLoc = WorldLocation;
	if (UWorld* World = GetWorld())
	{
		FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideCarryPutDown), false, this);
		if (Char)
		{
			Params.AddIgnoredActor(Char);
		}
		if (Char)
		{
			FHitResult WallHit;
			const FVector Chest = Char->GetActorLocation();
			const FVector DesiredFlat(WorldLocation.X, WorldLocation.Y, Chest.Z);
			if (World->LineTraceSingleByChannel(WallHit, Chest, DesiredFlat, ECC_Visibility, Params))
			{
				SafeLoc.X = WallHit.ImpactPoint.X - (DesiredFlat - Chest).GetSafeNormal().X * 32.0f;
				SafeLoc.Y = WallHit.ImpactPoint.Y - (DesiredFlat - Chest).GetSafeNormal().Y * 32.0f;
			}
		}
		FHitResult FloorHit;
		if (World->LineTraceSingleByChannel(FloorHit, SafeLoc + FVector(0.0f, 0.0f, 120.0f), SafeLoc - FVector(0.0f, 0.0f, 220.0f), ECC_Visibility, Params))
		{
			SafeLoc.Z = FloorHit.ImpactPoint.Z;
		}
	}

	SetActorLocationAndRotation(SafeLoc, WorldRotation);
	if (ItemMesh)
	{
		ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	bBouncing = true;
	BounceTimer = 0.0f;
	SetActorTickEnabled(true);
}

void ALakesideCarryItemActor::SnapInstallToSlot(ALakesideInstallSlotActor* Slot, bool bSilent)
{
	if (!IsValid(Slot))
	{
		return;
	}
	if (ALakesideCharacter* Char = CarryingCharacter.Get())
	{
		if (Char->GetCarriedItem() == this)
		{
			Char->SetCarriedItem(nullptr);
		}
	}
	bIsCarried = false;
	bIsInstalled = true;
	SetActorLocationAndRotation(Slot->GetActorLocation(), Slot->GetActorRotation());
	if (ItemMesh)
	{
		ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	Slot->MarkInstalled(this, bSilent);
	bBouncing = true;
	BounceTimer = 0.0f;
	SetActorTickEnabled(true);
}

void ALakesideCarryItemActor::ResetCarryState()
{
	if (ALakesideCharacter* Char = CarryingCharacter.Get())
	{
		if (Char->GetCarriedItem() == this)
		{
			Char->SetCarriedItem(nullptr);
		}
	}
	bIsCarried = false;
	bIsInstalled = false;
	bBouncing = false;
	SetActorTransform(InitialTransform);
	if (ItemMesh)
	{
		ItemMesh->SetRelativeScale3D(ItemScale);
		ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	SetActorTickEnabled(false);
}

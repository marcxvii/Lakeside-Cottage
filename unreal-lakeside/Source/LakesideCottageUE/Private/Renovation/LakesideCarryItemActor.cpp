#include "Renovation/LakesideCarryItemActor.h"
#include "Core/LakesideAudioSubsystem.h"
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

	VisualPivot = CreateDefaultSubobject<USceneComponent>(TEXT("VisualPivot"));
	VisualPivot->SetupAttachment(SceneRoot);
	VisualPivot->SetRelativeLocation(FVector::ZeroVector);
	VisualPivot->SetRelativeScale3D(FVector::OneVector);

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
	if (ActorHasTag(TEXT("M2_Carry_Firewood")))
	{
		// Keep the carry volume as a single invisible interaction target.
		ItemMesh->SetVisibility(false);
		ItemMesh->SetCastShadow(false);
		auto* Steel = LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Materials/M_Lodge_SteelBlack.M_Lodge_SteelBlack"));
		auto* Wood = LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Materials/M_Lodge_WoodExt.M_Lodge_WoodExt"));
		auto* LogMesh = LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
		auto Part = [&](FVector Center, FVector Size, bool bLog = false)
		{
			auto* Piece = NewObject<UStaticMeshComponent>(this);
			Piece->SetupAttachment(VisualPivot ? VisualPivot.Get() : SceneRoot.Get());
			Piece->SetStaticMesh(bLog ? LogMesh : static_cast<UStaticMesh*>(ItemMesh->GetStaticMesh()));
			Piece->SetMaterial(0,bLog ? Wood : Steel);
			Piece->SetRelativeLocation(Center);
			if (bLog) Piece->SetRelativeRotation(FRotator(0,0,90));
			Piece->SetRelativeScale3D(Size/100.);
			Piece->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			Piece->RegisterComponent();
		};
		Part({0,0,2},{66,36,4});
		for (double X : {-31.,31.})
		{
			for (double Y : {-16.,16.}) Part({X,Y,23},{3,3,40});
			Part({X,0,42},{3,35,3});
		}
		for (int Row=0; Row<3; ++Row)
		{
			for (int I=0; I<5-Row; ++I)
				Part({(I-2+Row*.5)*11,0,9.5+Row*9.6},{10.9,10.9,39.-I%3*2},true);
		}
	}
}

void ALakesideCarryItemActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (bInstallSliding)
	{
		InstallSlideTimer += DeltaTime;
		const float T = FMath::Clamp(InstallSlideTimer / 0.26f, 0.0f, 1.0f);
		const float Ease = 1.0f - FMath::Pow(1.0f - T, 3.0f);
		// Rotate faster than translation so the rack aligns before its corners
		// sweep the slot neighbours. Descent is gated on alignment progress,
		// not raw time: it holds the carried height until translation and
		// rotation are both at least 65 percent aligned, so the footprint
		// clears the hearth slab east face (X=-65, top Z=50, only 10 cm from
		// the final west edge) before the base drops below the slab top. The
		// arc is capped at 5 cm so the rack does not sweep the slab edge in view.
		const float RotEase = 1.0f - FMath::Pow(1.0f - T, 4.5f);
		const float Align = FMath::Min(Ease, RotEase);
		const float DescendT = FMath::Clamp((Align - 0.65f) / 0.35f, 0.0f, 1.0f);
		const float ZEase = DescendT * DescendT * (3.0f - 2.0f * DescendT);
		const float ArcLift = FMath::Clamp(FVector::Distance(InstallFromTransform.GetLocation(), InstallToTransform.GetLocation()) * 0.05f, 0.0f, 5.0f);
		FVector Loc = FMath::Lerp(InstallFromTransform.GetLocation(), InstallToTransform.GetLocation(), Ease);
		Loc.Z = FMath::Lerp(InstallFromTransform.GetLocation().Z, InstallToTransform.GetLocation().Z, ZEase)
			+ FMath::Sin(T * PI) * ArcLift;
		const FQuat Rot = FQuat::Slerp(InstallFromTransform.GetRotation(), InstallToTransform.GetRotation(), RotEase);
		SetActorLocationAndRotation(Loc, Rot.Rotator());
		if (T < 1.0f)
		{
			return;
		}
		bInstallSliding = false;
		SetActorLocationAndRotation(InstallToTransform.GetLocation(), InstallToTransform.GetRotation().Rotator());
		if (ItemMesh)
		{
			ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
			ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		}
		if (ALakesideInstallSlotActor* Slot = PendingInstallSlot.Get())
		{
			Slot->NotifyInstallLanded();
		}
		PendingInstallSlot.Reset();
		if (UWorld* World = GetWorld())
		{
			if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
			{
				Audio->PlayCarryInstall(GetActorLocation());
			}
		}
		if (VisualPivot)
		{
			VisualPivot->SetRelativeScale3D(FVector::OneVector);
		}
		bBouncing = true;
		BounceTimer = 0.0f;
		return;
	}

	if (bBouncing)
	{
		BounceTimer += DeltaTime;
		const float T = FMath::Clamp(BounceTimer / 0.24f, 0.0f, 1.0f);
		const float Squash = FMath::Sin(T * PI) * 0.09f;
		// M2 firewood pieces live on VisualPivot; a non-M2 fallback actor has no
		// pivot children and its visible mesh is ItemMesh, so bounce that instead.
		const bool bPivotHasVisuals = VisualPivot && VisualPivot->GetAttachChildren().Num() > 0;
		if (bPivotHasVisuals)
		{
			VisualPivot->SetRelativeScale3D(FVector(1.0f + Squash * 0.5f, 1.0f + Squash * 0.5f, 1.0f - Squash));
		}
		else if (ItemMesh)
		{
			ItemMesh->SetRelativeScale3D(FVector(ItemScale.X + Squash * 0.5f, ItemScale.Y + Squash * 0.5f, ItemScale.Z - Squash));
		}
		if (T >= 1.0f)
		{
			if (VisualPivot)
			{
				VisualPivot->SetRelativeScale3D(FVector::OneVector);
			}
			if (!bPivotHasVisuals && ItemMesh)
			{
				ItemMesh->SetRelativeScale3D(ItemScale);
			}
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
		ResetCarryState();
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
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayCarryPickup(GetActorLocation());
		}
	}
	bIsCarried = true;
	bBouncing = false;
	BounceTimer = 0.0f;
	bInstallSliding = false;
	PendingInstallSlot.Reset();
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
	}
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
			Sub->EmitToast(FText::FromString(TEXT("搬到壁炉右边，对准地上的标记按 E")), 2.8f);
		}
	}
}

void ALakesideCarryItemActor::PutDown(const FVector& WorldLocation, const FRotator& WorldRotation)
{
	ALakesideCharacter* Char = CarryingCharacter.Get();

	FVector SafeLoc = WorldLocation;
	bool bSafe = false;
	if (UWorld* World = GetWorld())
	{
		FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideCarryPutDown), false, this);
		if (Char)
		{
			Params.AddIgnoredActor(Char);
		}
		FHitResult FloorHit;
		if (ItemMesh && ItemMesh->GetStaticMesh() && World->LineTraceSingleByChannel(FloorHit,
			SafeLoc + FVector(0,0,120), SafeLoc - FVector(0,0,220), ECC_Visibility, Params) && FloorHit.ImpactNormal.Z > 0.98f)
		{
			SafeLoc.Z = FloorHit.ImpactPoint.Z;
			const FBox Bounds = ItemMesh->GetStaticMesh()->GetBoundingBox();
			const FVector Extent = Bounds.GetExtent() * ItemMesh->GetComponentScale();
			const FVector Offset = ItemMesh->GetRelativeTransform().TransformPosition(Bounds.GetCenter()) * GetActorScale3D();
			const FVector Center = SafeLoc + WorldRotation.RotateVector(Offset);
			bSafe = true;
			for (double X : {-1.,1.})
			{
				for (double Y : {-1.,1.})
				{
					FVector Corner = Center + WorldRotation.RotateVector(FVector(Extent.X*X,Extent.Y*Y,0));
					Corner.Z = SafeLoc.Z;
					FHitResult Support;
					if (!World->LineTraceSingleByChannel(Support, Corner + FVector(0,0,2), Corner - FVector(0,0,2), ECC_Visibility, Params)
						|| Support.ImpactNormal.Z < 0.98f) bSafe = false;
				}
			}
			// Leave a tiny floor clearance, but test the full horizontal footprint.
			const FCollisionShape Shape = FCollisionShape::MakeBox(FVector(Extent.X,Extent.Y,FMath::Max(0.1,Extent.Z-0.5)));
			FCollisionQueryParams OverParams(SCENE_QUERY_STAT(LakesideCarryOverlap), false, this);
			if (World->OverlapBlockingTestByChannel(Center, WorldRotation.Quaternion(), ECC_Pawn, Shape, OverParams)) bSafe = false;
			if (Char)
			{
				FHitResult Obstruction;
				if (World->SweepSingleByChannel(Obstruction, Char->GetActorLocation(), Center,
					WorldRotation.Quaternion(), ECC_Pawn, Shape, Params)) bSafe = false;
			}
		}
	}
	if (!bSafe)
	{
		if (UWorld* World = GetWorld())
			if (auto* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
				Sub->EmitToast(FText::FromString(TEXT("这里放不稳，换块空地")), 2.0f);
		return;
	}
	if (Char && Char->GetCarriedItem() == this) Char->SetCarriedItem(nullptr);
	CarryingCharacter.Reset();
	bIsCarried = false;

	SetActorLocationAndRotation(SafeLoc, WorldRotation);
	if (ItemMesh)
	{
		ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayCarryDrop(SafeLoc);
		}
	}
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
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
	// Duplicate non-silent installs are ignored; a silent (re)load cancels any
	// in-flight slide below and lands instantly instead.
	if (bInstallSliding && !bSilent)
	{
		return;
	}
	if (bIsInstalled && !bInstallSliding)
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
	CarryingCharacter.Reset();
	bIsCarried = false;
	// Commit completion immediately, even mid-slide: occupancy, errand refresh
	// and the save label land now so save/exit during the slide cannot lose it.
	// Sound, burst and toast are deferred to landing (NotifyInstallLanded).
	bIsInstalled = true;
	bBouncing = false;
	BounceTimer = 0.0f;
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
	}
	if (bSilent)
	{
		bInstallSliding = false;
		InstallSlideTimer = 0.0f;
		PendingInstallSlot.Reset();
		SetActorLocationAndRotation(Slot->GetActorLocation(), Slot->GetActorRotation());
		if (ItemMesh)
		{
			ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
			ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		}
		Slot->MarkInstalled(this, true);
		SetActorTickEnabled(false);
		return;
	}
	InstallFromTransform = GetActorTransform();
	InstallToTransform = FTransform(Slot->GetActorRotation(), Slot->GetActorLocation(), FVector::OneVector);
	InstallSlideTimer = 0.0f;
	PendingInstallSlot = Slot;
	bInstallSliding = true;
	if (ItemMesh)
	{
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	Slot->MarkInstalled(this, true);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RefreshAndBroadcastStats();
			Sub->PersistCompletedTargets();
		}
	}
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
	bInstallSliding = false;
	InstallSlideTimer = 0.0f;
	PendingInstallSlot.Reset();
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
	}
	CarryingCharacter.Reset();
	SetActorTransform(InitialTransform);
	if (ItemMesh)
	{
		ItemMesh->SetRelativeScale3D(ItemScale);
		ItemMesh->SetCollisionProfileName(TEXT("BlockAll"));
		ItemMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
	SetActorTickEnabled(false);
}

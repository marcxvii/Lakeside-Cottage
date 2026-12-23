#include "Interaction/LakesideDoorActor.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "LakesideCottageUE.h"
#include "Core/LakesideAudioSubsystem.h"

ALakesideDoorActor::ALakesideDoorActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	DoorPivot = CreateDefaultSubobject<USceneComponent>(TEXT("DoorPivot"));
	DoorPivot->SetupAttachment(SceneRoot);

	DoorMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("DoorMesh"));
	DoorMesh->SetupAttachment(DoorPivot);
	DoorMesh->SetMobility(EComponentMobility::Movable);
	DoorMesh->SetCollisionProfileName(TEXT("BlockAll"));

	OpenPromptText = FText::FromString(TEXT("E 开门"));
	ClosePromptText = FText::FromString(TEXT("E 关门"));
}

void ALakesideDoorActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	bIsOpen = bStartOpen;
	CurrentYaw = bIsOpen ? OpenYaw : ClosedYaw;
	TargetYaw = CurrentYaw;
	ApplyDoorRotation(CurrentYaw);
	UpdateDoorCollision(false);
}

void ALakesideDoorActor::BeginPlay()
{
	Super::BeginPlay();
	if (ActorHasTag(TEXT("OakDoor")) && DoorMesh)
	{
		const double Width = DoorMesh->GetRelativeScale3D().Y * 100;
		const double Height = DoorMesh->GetRelativeScale3D().Z * 100;
		auto* Black = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_SteelBlack.M_Lodge_SteelBlack"));
		auto* Brass = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_Brass.M_Lodge_Brass"));
		auto Detail = [&](FVector Center, FVector Size, UMaterialInterface* Finish)
		{
			auto* Part = NewObject<UStaticMeshComponent>(this);
			Part->SetupAttachment(DoorPivot);
			Part->SetStaticMesh(DoorMesh->GetStaticMesh());
			Part->SetMaterial(0,Finish);
			Part->SetRelativeLocation(Center);
			Part->SetRelativeScale3D(Size/100.);
			Part->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			Part->RegisterComponent();
		};
		for (double Side : {-1.,1.})
		{
			Detail({Side*2.3,-Width+16,Height/2},{.35,3,Height},Black);
			Detail({Side*2.3,-Width+19,Height/2},{.35,.7,Height},Brass);
			Detail({Side*2.8,-Width+9,99},{1.2,5,22},Black);
			Detail({Side*5,-Width+9,105},{4,2,2},Brass);
			Detail({Side*7,-Width+15,105},{2,14,2},Brass);
		}
	}
	bIsOpen = bStartOpen;
	CurrentYaw = bIsOpen ? OpenYaw : ClosedYaw;
	TargetYaw = CurrentYaw;
	ApplyDoorRotation(CurrentYaw);
	UpdateDoorCollision(false);
}

void ALakesideDoorActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (!bIsMoving)
	{
		SetActorTickEnabled(false);
		return;
	}

	CurrentYaw = FMath::FInterpTo(CurrentYaw, TargetYaw, DeltaTime, SwingSpeed);
	if (FMath::Abs(CurrentYaw - TargetYaw) < 0.25f)
	{
		CurrentYaw = TargetYaw;
		bIsMoving = false;
		SetActorTickEnabled(false);
		UpdateDoorCollision(false);
	}
	ApplyDoorRotation(CurrentYaw);
}

FText ALakesideDoorActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	return bIsOpen ? ClosePromptText : OpenPromptText;
}

bool ALakesideDoorActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return true;
}

void ALakesideDoorActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	SetOpen(!bIsOpen, false);
}

void ALakesideDoorActor::SetOpen(bool bNewOpen, bool bInstant)
{
	if (bIsOpen == bNewOpen && !bInstant)
	{
		return;
	}

	bIsOpen = bNewOpen;
	TargetYaw = bIsOpen ? OpenYaw : ClosedYaw;

	if (bInstant)
	{
		CurrentYaw = TargetYaw;
		bIsMoving = false;
		SetActorTickEnabled(false);
		ApplyDoorRotation(CurrentYaw);
		UpdateDoorCollision(false);
	}
	else
	{
		bIsMoving = true;
		UpdateDoorCollision(true);
		SetActorTickEnabled(true);
	}

	// Instant teleports (save restore / construction) must not play a swing sound
	// even when the state value is rewritten to itself.
	if (!bInstant)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
			{
				Audio->PlayDoorSound(bIsOpen, GetActorLocation());
			}
		}
	}
	UE_LOG(LogLakeside, Log, TEXT("Door %s -> %s"), *GetActorNameOrLabel(), bIsOpen ? TEXT("Open") : TEXT("Closed"));
	OnDoorStateChanged.Broadcast(bIsOpen);
}

void ALakesideDoorActor::ApplyDoorRotation(float YawDegrees)
{
	if (DoorPivot)
	{
		DoorPivot->SetRelativeRotation(FRotator(0.0f, YawDegrees, 0.0f));
	}
}

void ALakesideDoorActor::UpdateDoorCollision(bool bMoving)
{
	if (!DoorMesh)
	{
		return;
	}

	if (bMoving)
	{
		// Keep visibility trace active while swinging without shoving the player capsule.
		DoorMesh->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
		DoorMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
		DoorMesh->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
		return;
	}

	if (bIsOpen && bDisableCollisionWhenOpen)
	{
		DoorMesh->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
		DoorMesh->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
		DoorMesh->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
	}
	else
	{
		DoorMesh->SetCollisionProfileName(TEXT("BlockAll"));
		DoorMesh->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	}
}

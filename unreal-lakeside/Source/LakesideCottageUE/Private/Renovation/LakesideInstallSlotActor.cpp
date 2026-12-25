#include "Renovation/LakesideInstallSlotActor.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideCarryItemActor.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesideInstallSlotActor::ALakesideInstallSlotActor()
{
	PrimaryActorTick.bCanEverTick = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	GuidePadMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("GuidePadMesh"));
	GuidePadMesh->SetupAttachment(SceneRoot);
	GuidePadMesh->SetRelativeLocation(FVector(0.0f, 0.0f, 0.35f));
	GuidePadMesh->SetRelativeScale3D(FVector(0.72f, 0.44f, 0.006f));
	GuidePadMesh->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
	GuidePadMesh->SetCollisionResponseToAllChannels(ECR_Ignore);
	GuidePadMesh->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
	GuidePadMesh->SetCastShadow(false);

	SlotLabel = FText::FromString(TEXT("壁炉旁安装位"));
}

void ALakesideInstallSlotActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	if (UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")))
	{
		GuidePadMesh->SetStaticMesh(Cube);
	}
	if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadPreviewMaterial())
	{
		if (UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, this))
		{
			MID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.32f, 0.68f, 0.50f, 1.0f));
			MID->SetScalarParameterValue(TEXT("Opacity"), 0.26f);
			GuidePadMesh->SetMaterial(0, MID);
		}
	}
}

void ALakesideInstallSlotActor::BeginPlay()
{
	Super::BeginPlay();
	OnConstruction(GetActorTransform());

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterCarrySlot(this);
		}
	}
}

void ALakesideInstallSlotActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterCarrySlot(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

FText ALakesideInstallSlotActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bOccupied)
	{
		return FText::GetEmpty();
	}
	if (IsValid(Interactor) && Interactor->GetCarriedItem() && Interactor->GetCarriedItem()->CarryTag == ExpectedCarryTag)
	{
		return FText::Format(FText::FromString(TEXT("E 安放到{0}")), SlotLabel);
	}
	return FText::FromString(TEXT("此处可放柴火木架"));
}

bool ALakesideInstallSlotActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return !bOccupied && IsValid(Interactor);
}

void ALakesideInstallSlotActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor) || bOccupied)
	{
		return;
	}
	ALakesideCarryItemActor* Carried = Interactor->GetCarriedItem();
	if (IsValid(Carried) && Carried->CarryTag == ExpectedCarryTag)
	{
		Carried->SnapInstallToSlot(this, false);
	}
}

void ALakesideInstallSlotActor::MarkInstalled(ALakesideCarryItemActor* Item, bool bSilent)
{
	bOccupied = true;
	InstalledItem = Item;
	if (GuidePadMesh)
	{
		GuidePadMesh->SetVisibility(false);
		GuidePadMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	if (!bSilent)
	{
		NotifyInstallLanded();
	}
}

void ALakesideInstallSlotActor::NotifyInstallLanded()
{
	if (!bOccupied || bLandedNotified)
	{
		return;
	}
	bLandedNotified = true;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->SpawnBurstParticles(GetActorLocation() + FVector(0.0f, 0.0f, 8.0f), FVector::UpVector, FLinearColor(0.84f, 0.72f, 0.50f, 1.0f), 6, 120.0f, 2.2f);
			Sub->NotifyCarryInstalled(this);
		}
	}
}

void ALakesideInstallSlotActor::ResetSlotState()
{
	bOccupied = false;
	bLandedNotified = false;
	if (ALakesideCarryItemActor* Item = InstalledItem.Get())
	{
		InstalledItem.Reset();
		Item->ResetCarryState();
	}
	if (GuidePadMesh)
	{
		GuidePadMesh->SetVisibility(true);
		GuidePadMesh->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
	}
}

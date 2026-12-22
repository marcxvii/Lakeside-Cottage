#include "Renovation/LakesidePlacedFurnitureActor.h"
#include "Components/SceneComponent.h"
#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesidePlacementComponent.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesidePlacedFurnitureActor::ALakesidePlacedFurnitureActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	FurnitureMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("FurnitureMesh"));
	FurnitureMesh->SetupAttachment(SceneRoot);
	FurnitureMesh->SetMobility(EComponentMobility::Movable);
	FurnitureMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
}

void ALakesidePlacedFurnitureActor::InitializeFurniture(FName InId, const FText& InName, int32 InPaidPrice,
	UStaticMesh* InMesh, const FVector& InScale, const FLinearColor& InTint)
{
	FurnitureId = InId;
	DisplayName = InName;
	PaidPrice = InPaidPrice;
	TargetScale = InScale;

	if (FurnitureMesh && InMesh)
	{
		FurnitureMesh->SetStaticMesh(InMesh);
		const FBox Bounds = InMesh->GetBoundingBox();
		const float MinZ = Bounds.Min.Z * InScale.Z;
		FurnitureMesh->SetRelativeLocation(FVector(0.0f, 0.0f, -MinZ));
		FurnitureMesh->SetRelativeScale3D(InScale * 0.88f);
		// Imported furniture may have no simple collision. Keep its approved
		// footprint stable during the placement animation.
		auto* Footprint = NewObject<UBoxComponent>(this);
		Footprint->SetupAttachment(SceneRoot);
		Footprint->SetBoxExtent(Bounds.GetExtent() * InScale);
		Footprint->SetRelativeLocation(Bounds.GetCenter() * InScale - FVector(0,0,MinZ));
		Footprint->SetCollisionProfileName(TEXT("BlockAllDynamic"));
		Footprint->RegisterComponent();

		if (InMesh->GetName().Contains(TEXT("Cube")))
		{
			if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial())
			{
				if (UMaterialInstanceDynamic* MID = UMaterialInstanceDynamic::Create(BaseMat, this))
				{
					MID->SetVectorParameterValue(TEXT("Color"), InTint);
					FurnitureMesh->SetMaterial(0, MID);
				}
			}
		}
	}

	bPopping = true;
	PopTimer = 0.0f;
	SetActorTickEnabled(true);
}

void ALakesidePlacedFurnitureActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (!bPopping || !FurnitureMesh)
	{
		SetActorTickEnabled(false);
		return;
	}
	PopTimer += DeltaTime;
	const float T = FMath::Clamp(PopTimer / 0.18f, 0.0f, 1.0f);
	const FVector Scale = TargetScale * FMath::InterpEaseOut(0.88f, 1.f, T, 2.f);
	FurnitureMesh->SetRelativeScale3D(Scale);
	if (const UStaticMesh* Mesh = FurnitureMesh->GetStaticMesh())
	{
		FurnitureMesh->SetRelativeLocation(FVector(0, 0, -Mesh->GetBoundingBox().Min.Z * Scale.Z));
	}
	if (T >= 1.0f)
	{
		FurnitureMesh->SetRelativeScale3D(TargetScale);
		bPopping = false;
		SetActorTickEnabled(false);
	}
}

FText ALakesidePlacedFurnitureActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	return FText::Format(FText::FromString(TEXT("按 E 收起{0}，退回 ¥{1}")), DisplayName, FText::AsNumber(PaidPrice));
}

bool ALakesidePlacedFurnitureActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return IsValid(Interactor);
}

void ALakesidePlacedFurnitureActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor))
	{
		return;
	}
	if (ULakesidePlacementComponent* Placement = Interactor->GetPlacementComponent())
	{
		Placement->RemoveFurniture(this);
	}
}

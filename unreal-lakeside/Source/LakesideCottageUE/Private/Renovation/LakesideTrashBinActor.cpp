#include "Renovation/LakesideTrashBinActor.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Components/BoxComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"
#include "Renovation/LakesideTrashActor.h"

ALakesideTrashBinActor::ALakesideTrashBinActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	BinMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BinMesh"));
	BinMesh->SetupAttachment(SceneRoot);
	BinMesh->SetRelativeLocation(FVector(0.0f, 0.0f, 24.0f));
	BinMesh->SetRelativeScale3D(FVector(0.46f, 0.46f, 0.48f));
	BinMesh->SetCollisionProfileName(TEXT("BlockAll"));

	RimMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("RimMesh"));
	RimMesh->SetupAttachment(SceneRoot);
	RimMesh->SetRelativeLocation(FVector(0.0f, 0.0f, 48.0f));
	RimMesh->SetRelativeScale3D(FVector(0.50f, 0.50f, 0.06f));
	RimMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);

	CatchZone = CreateDefaultSubobject<UBoxComponent>(TEXT("CatchZone"));
	CatchZone->SetupAttachment(SceneRoot);
	CatchZone->SetRelativeLocation(FVector(0.0f, 0.0f, 56.0f));
	CatchZone->SetBoxExtent(FVector(44.0f, 44.0f, 38.0f));
	CatchZone->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
	CatchZone->SetCollisionResponseToAllChannels(ECR_Ignore);
	CatchZone->SetCollisionResponseToChannel(ECC_WorldDynamic, ECR_Overlap);
	CatchZone->SetGenerateOverlapEvents(true);
}

void ALakesideTrashBinActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	ApplyVisuals();
}

void ALakesideTrashBinActor::ApplyVisuals()
{
	UStaticMesh* Cyl = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial();
	if (Cyl)
	{
		if (!BinMesh->GetStaticMesh())
		{
			BinMesh->SetStaticMesh(Cyl);
		}
		if (!RimMesh->GetStaticMesh())
		{
			RimMesh->SetStaticMesh(Cyl);
		}
	}
	if (BaseMat)
	{
		if (UMaterialInstanceDynamic* BodyMID = UMaterialInstanceDynamic::Create(BaseMat, this))
		{
			BodyMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.20f, 0.22f, 0.24f, 1.0f));
			BinMesh->SetMaterial(0, BodyMID);
		}
		if (UMaterialInstanceDynamic* RimMID = UMaterialInstanceDynamic::Create(BaseMat, this))
		{
			RimMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.48f, 0.50f, 0.44f, 1.0f));
			RimMesh->SetMaterial(0, RimMID);
		}
	}
}

void ALakesideTrashBinActor::BeginPlay()
{
	Super::BeginPlay();
	ApplyVisuals();
	CatchZone->OnComponentBeginOverlap.AddDynamic(this, &ALakesideTrashBinActor::HandleCatchOverlap);
}

void ALakesideTrashBinActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (!bBouncing)
	{
		SetActorTickEnabled(false);
		return;
	}
	BounceTimer += DeltaTime;
	const float T = FMath::Clamp(BounceTimer / 0.22f, 0.0f, 1.0f);
	const float Pulse = FMath::Sin(T * PI) * 0.08f;
	BinMesh->SetRelativeScale3D(FVector(0.46f + Pulse, 0.46f + Pulse, 0.48f - Pulse * 0.8f));
	if (T >= 1.0f)
	{
		BinMesh->SetRelativeScale3D(FVector(0.46f, 0.46f, 0.48f));
		bBouncing = false;
		SetActorTickEnabled(false);
	}
}

FVector ALakesideTrashBinActor::GetDropTargetLocation() const
{
	return GetActorLocation() + FVector(0.0f, 0.0f, 36.0f);
}

FText ALakesideTrashBinActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (IsValid(Interactor) && Interactor->GetHeldTrash())
	{
		return FText::FromString(TEXT("E 丢进废料筐"));
	}
	return FText::GetEmpty();
}

bool ALakesideTrashBinActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return IsValid(Interactor) && IsValid(Interactor->GetHeldTrash());
}

void ALakesideTrashBinActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (!IsValid(Interactor))
	{
		return;
	}
	if (ALakesideTrashActor* Held = Interactor->GetHeldTrash())
	{
		Held->DepositIntoBin(GetDropTargetLocation());
		TriggerBounce();
	}
}

void ALakesideTrashBinActor::HandleCatchOverlap(UPrimitiveComponent* OverlappedComponent, AActor* OtherActor,
	UPrimitiveComponent* OtherComp, int32 OtherBodyIndex, bool bFromSweep, const FHitResult& SweepResult)
{
	if (ALakesideTrashActor* Trash = Cast<ALakesideTrashActor>(OtherActor))
	{
		if (!Trash->IsCleared() && !Trash->IsHeld())
		{
			if (UWorld* World = GetWorld())
			{
				if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
				{
					Audio->PlayTrashBinDeposit(GetActorLocation());
				}
			}
			Trash->DepositIntoBin(GetDropTargetLocation());
			TriggerBounce();
		}
	}
}

void ALakesideTrashBinActor::TriggerBounce()
{
	bBouncing = true;
	BounceTimer = 0.0f;
	SetActorTickEnabled(true);
}

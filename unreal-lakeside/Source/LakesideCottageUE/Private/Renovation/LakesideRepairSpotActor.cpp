#include "Renovation/LakesideRepairSpotActor.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesideRepairSpotActor::ALakesideRepairSpotActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	VisualPivot = CreateDefaultSubobject<USceneComponent>(TEXT("VisualPivot"));
	VisualPivot->SetupAttachment(SceneRoot);

	BrokenPlankA = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BrokenPlankA"));
	BrokenPlankA->SetupAttachment(VisualPivot);
	BrokenPlankA->SetCollisionProfileName(TEXT("BlockAll"));

	BrokenPlankB = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BrokenPlankB"));
	BrokenPlankB->SetupAttachment(VisualPivot);
	BrokenPlankB->SetCollisionProfileName(TEXT("BlockAll"));

	CrackAccent = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("CrackAccent"));
	CrackAccent->SetupAttachment(VisualPivot);
	CrackAccent->SetCollisionEnabled(ECollisionEnabled::NoCollision);

	SpotLabel = FText::FromString(TEXT("翘起木板"));
}

void ALakesideRepairSpotActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadSolidMaterial();

	if (Cube)
	{
		if (!BrokenPlankA->GetStaticMesh())
		{
			BrokenPlankA->SetStaticMesh(Cube);
		}
		if (!BrokenPlankB->GetStaticMesh())
		{
			BrokenPlankB->SetStaticMesh(Cube);
		}
		if (!CrackAccent->GetStaticMesh())
		{
			CrackAccent->SetStaticMesh(Cube);
		}
	}

	if (BaseMat)
	{
		PlankMID = UMaterialInstanceDynamic::Create(BaseMat, this);
		if (PlankMID)
		{
			BrokenPlankA->SetMaterial(0, PlankMID);
			BrokenPlankB->SetMaterial(0, PlankMID);
		}
		if (UMaterialInstanceDynamic* CrackMID = UMaterialInstanceDynamic::Create(BaseMat, this))
		{
			CrackMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.08f, 0.05f, 0.03f, 1.0f));
			CrackAccent->SetMaterial(0, CrackMID);
		}
	}

	ApplyDamagePose(bIsRepaired ? 0.0f : 1.0f);
}

void ALakesideRepairSpotActor::BeginPlay()
{
	Super::BeginPlay();
	OnConstruction(GetActorTransform());

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterRepairSpot(this);
		}
	}
}

void ALakesideRepairSpotActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterRepairSpot(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

void ALakesideRepairSpotActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (!bBouncing)
	{
		SetActorTickEnabled(false);
		return;
	}
	BounceTimer += DeltaTime;
	const float T = FMath::Clamp(BounceTimer / 0.16f, 0.0f, 1.0f);
	const float Squash = FMath::Sin(T * PI) * 0.18f;
	VisualPivot->SetRelativeScale3D(FVector(1.0f + Squash * 0.25f, 1.0f + Squash * 0.25f, 1.0f - Squash));
	if (T >= 1.0f)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
		bBouncing = false;
		SetActorTickEnabled(false);
	}
}

FText ALakesideRepairSpotActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsRepaired)
	{
		return FText::GetEmpty();
	}
	if (IsValid(Interactor) && Interactor->GetCurrentTool() == ELakesideTool::Hammer)
	{
		const int32 Left = FMath::Max(1, MaxHits - HitsDone);
		return FText::Format(FText::FromString(TEXT("点击左键钉牢{0}，还差{1}下")), SpotLabel, FText::AsNumber(Left));
	}
	return FText::Format(FText::FromString(TEXT("E 换锤子修补{0}")), SpotLabel);
}

bool ALakesideRepairSpotActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return !bIsRepaired && IsValid(Interactor);
}

void ALakesideRepairSpotActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (IsValid(Interactor) && Interactor->GetCurrentTool() != ELakesideTool::Hammer)
	{
		Interactor->SetCurrentTool(ELakesideTool::Hammer);
	}
}

bool ALakesideRepairSpotActor::Strike(ALakesideCharacter* Interactor)
{
	if (bIsRepaired)
	{
		return false;
	}

	HitsDone = FMath::Clamp(HitsDone + 1, 0, MaxHits);
	const float DamageRatio = 1.0f - (static_cast<float>(HitsDone) / static_cast<float>(MaxHits));
	ApplyDamagePose(DamageRatio);

	bBouncing = true;
	BounceTimer = 0.0f;
	SetActorTickEnabled(true);

	if (IsValid(Interactor))
	{
		// Tactile single-impulse camera kick (gentle, well within comfort budget)
		Interactor->TriggerCameraKick(-0.75f - 0.15f * HitsDone, 0.12f);
	}

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->SpawnBurstParticles(GetActorLocation() + FVector(0.0f, 0.0f, 6.0f), FVector::UpVector, FLinearColor(0.62f, 0.44f, 0.24f, 1.0f), 7, 175.0f, 2.8f);
		}
	}

	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayHammerHit(HitsDone, HitsDone >= MaxHits, GetActorLocation());
		}
	}

	if (HitsDone >= MaxHits)
	{
		SetRepairedInstant(false);
		return true;
	}
	return false;
}

void ALakesideRepairSpotActor::SetRepairedInstant(bool bSilent)
{
	if (bIsRepaired)
	{
		return;
	}
	bIsRepaired = true;
	HitsDone = MaxHits;
	ApplyDamagePose(0.0f);

	if (!bSilent)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->NotifyRepairCompleted(this);
			}
		}
	}
}

void ALakesideRepairSpotActor::ResetRepairState()
{
	bIsRepaired = false;
	HitsDone = 0;
	bBouncing = false;
	VisualPivot->SetRelativeScale3D(FVector::OneVector);
	ApplyDamagePose(1.0f);
}

void ALakesideRepairSpotActor::ApplyDamagePose(float DamageRatio)
{
	const float D = FMath::Clamp(DamageRatio, 0.0f, 1.0f);
	if (BrokenPlankA)
	{
		BrokenPlankA->SetRelativeScale3D(FVector(PlankSize.X * 0.52f, PlankSize.Y, PlankSize.Z));
		BrokenPlankA->SetRelativeLocation(FVector(-22.0f, -D * 3.0f, 2.5f + D * 6.0f));
		BrokenPlankA->SetRelativeRotation(FRotator(D * 14.0f, D * 5.0f, -D * 8.0f));
	}
	if (BrokenPlankB)
	{
		BrokenPlankB->SetRelativeScale3D(FVector(PlankSize.X * 0.52f, PlankSize.Y, PlankSize.Z));
		BrokenPlankB->SetRelativeLocation(FVector(22.0f, D * 3.0f, 2.5f + D * 4.5f));
		BrokenPlankB->SetRelativeRotation(FRotator(-D * 11.0f, -D * 4.0f, D * 7.0f));
	}
	if (CrackAccent)
	{
		CrackAccent->SetVisibility(D > 0.05f);
		CrackAccent->SetRelativeScale3D(FVector(0.06f * D + 0.01f, PlankSize.Y * 0.96f, 0.055f));
		CrackAccent->SetRelativeLocation(FVector(0.0f, 0.0f, 3.0f + D * 3.5f));
	}
	if (PlankMID)
	{
		const FLinearColor Worn(0.10f, 0.055f, 0.025f, 1.0f);
		const FLinearColor Fresh(0.28f, 0.16f, 0.08f, 1.0f);
		PlankMID->SetVectorParameterValue(TEXT("Color"), FMath::Lerp(Fresh, Worn, D));
	}
}

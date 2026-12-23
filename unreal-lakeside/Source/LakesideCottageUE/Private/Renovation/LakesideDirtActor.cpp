#include "Renovation/LakesideDirtActor.h"
#include "Components/BoxComponent.h"
#include "Components/DecalComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ALakesideDirtActor::ALakesideDirtActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	DirtDecal = CreateDefaultSubobject<UDecalComponent>(TEXT("DirtDecal"));
	DirtDecal->SetupAttachment(SceneRoot);
	DirtDecal->SetRelativeRotation(FRotator(-90.0f, 0.0f, 0.0f));
	DirtDecal->DecalSize = FVector(18.0f, 46.0f, 46.0f);

	StainOverlay = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("StainOverlay"));
	StainOverlay->SetupAttachment(SceneRoot);
	StainOverlay->SetRelativeLocation(FVector(0.0f, 0.0f, 0.6f));
	StainOverlay->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	StainOverlay->SetCastShadow(false);

	TraceBox = CreateDefaultSubobject<UBoxComponent>(TEXT("TraceBox"));
	TraceBox->SetupAttachment(SceneRoot);
	TraceBox->SetRelativeLocation(FVector(0.0f, 0.0f, 2.0f));
	TraceBox->SetBoxExtent(StainExtent);
	TraceBox->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
	TraceBox->SetCollisionResponseToAllChannels(ECR_Ignore);
	TraceBox->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
}

void ALakesideDirtActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	if (DirtDecal)
	{
		DirtDecal->DecalSize = FVector(FMath::Max(10.0f, StainExtent.Z * 1.4f), StainExtent.Y, StainExtent.X);
		if (CustomDecalMaterial)
		{
			DecalMID = UMaterialInstanceDynamic::Create(CustomDecalMaterial, this);
			DirtDecal->SetDecalMaterial(DecalMID);
		}
		else
		{
			DirtDecal->SetVisibility(false);
		}
	}
	if (TraceBox)
	{
		TraceBox->SetBoxExtent(StainExtent);
	}
	if (StainOverlay)
	{
		if (UStaticMesh* Plane = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane")))
		{
			StainOverlay->SetStaticMesh(Plane);
		}
		BaseOverlayScale = FVector(StainExtent.X * 2.2f / 100.0f, StainExtent.Y * 2.2f / 100.0f, 1.0f);
		StainOverlay->SetRelativeLocation(FVector(0.0f, 0.0f, 0.8f));
		StainOverlay->SetRelativeScale3D(BaseOverlayScale);
		if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadDirtMaterial())
		{
			OverlayMID = UMaterialInstanceDynamic::Create(BaseMat, this);
			if (OverlayMID)
			{
				OverlayMID->SetVectorParameterValue(TEXT("Color"), StainColor);
				OverlayMID->SetScalarParameterValue(TEXT("Opacity"), 0.86f);
				StainOverlay->SetMaterial(0, OverlayMID);
			}
		}
	}
	UpdateVisuals();
}

void ALakesideDirtActor::BeginPlay()
{
	Super::BeginPlay();
	OnConstruction(GetActorTransform());

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterDirt(this);
		}
	}
}

void ALakesideDirtActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterDirt(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

void ALakesideDirtActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (bIsCleaned || !bHintActive)
	{
		SetActorTickEnabled(false);
		return;
	}
	// Gentle pulse <= 1.2 Hz (well below 3 Hz comfort cap)
	HintPhase += DeltaTime * 1.2f * UE_TWO_PI;
	UpdateVisuals();
}

FText ALakesideDirtActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsCleaned)
	{
		return FText::GetEmpty();
	}
	if (IsValid(Interactor) && Interactor->GetCurrentTool() == ELakesideTool::Mop)
	{
		if (CleanProgress > 0.0f)
		{
			return FText::Format(FText::FromString(TEXT("按住左键继续擦洗\n已擦净 {0}%")),
				FText::AsNumber(FMath::FloorToInt(CleanProgress * 10.0f) * 10));
		}
		return FText::FromString(TEXT("按住左键擦净"));
	}
	return FText::FromString(TEXT("E 换拖把擦洗"));
}

bool ALakesideDirtActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return !bIsCleaned && IsValid(Interactor);
}

void ALakesideDirtActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (IsValid(Interactor) && Interactor->GetCurrentTool() != ELakesideTool::Mop)
	{
		Interactor->SetCurrentTool(ELakesideTool::Mop);
	}
}

bool ALakesideDirtActor::Scrub(float DeltaTime, float ScrubSpeedMultiplier)
{
	if (bIsCleaned)
	{
		return false;
	}

	CleanProgress = FMath::Clamp(CleanProgress + (DeltaTime * ScrubSpeedMultiplier) / FMath::Max(0.2f, ScrubDuration), 0.0f, 1.0f);
	LastParticleAccum += DeltaTime;
	if (LastParticleAccum >= 0.14f)
	{
		LastParticleAccum = 0.0f;
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->SpawnBurstParticles(GetActorLocation() + FVector(0.0f, 0.0f, 4.0f), FVector::UpVector, FLinearColor(0.76f, 0.85f, 0.90f, 1.0f), 3, 105.0f, 2.0f);
			}
		}
	}

	UpdateVisuals();

	if (CleanProgress >= 1.0f)
	{
		SetCleanedInstant(false);
		return true;
	}
	return false;
}

void ALakesideDirtActor::SetCleanedInstant(bool bSilent)
{
	if (bIsCleaned)
	{
		return;
	}
	bIsCleaned = true;
	bHintActive = false;
	CleanProgress = 1.0f;
	if (TraceBox)
	{
		TraceBox->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	if (StainOverlay)
	{
		StainOverlay->SetVisibility(false);
	}
	if (DirtDecal)
	{
		DirtDecal->SetVisibility(false);
	}
	SetActorTickEnabled(false);

	if (!bSilent)
	{
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
				Sub->SpawnBurstParticles(GetActorLocation() + FVector(0.0f, 0.0f, 5.0f), FVector::UpVector, FLinearColor(0.88f, 0.94f, 0.96f, 1.0f), 6, 130.0f, 2.2f);
				Sub->NotifyDirtCleaned(this);
			}
		}
	}
}

void ALakesideDirtActor::ResetDirtState()
{
	bIsCleaned = false;
	bHintActive = false;
	CleanProgress = 0.0f;
	HintPhase = 0.0f;
	LastParticleAccum = 0.0f;
	SetActorTickEnabled(false);
	if (TraceBox)
	{
		TraceBox->SetCollisionEnabled(ECollisionEnabled::QueryOnly);
		TraceBox->SetCollisionResponseToAllChannels(ECR_Ignore);
		TraceBox->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
	}
	if (StainOverlay)
	{
		StainOverlay->SetVisibility(true);
	}
	if (DirtDecal && CustomDecalMaterial)
	{
		DirtDecal->SetVisibility(true);
	}
	UpdateVisuals();
}

void ALakesideDirtActor::SetHintActive(bool bActive)
{
	if (bIsCleaned)
	{
		return;
	}
	bHintActive = bActive;
	SetActorTickEnabled(bHintActive);
	UpdateVisuals();
}

void ALakesideDirtActor::UpdateVisuals()
{
	const float Remaining = FMath::Max(0.0f, 1.0f - CleanProgress);
	// Keep a readable residue until the work is done. Shrinking and fading aggressively
	// together made a half-cleaned patch look finished, especially on a bright deck.
	const float ScaleFactor = FMath::Lerp(0.65f, 1.0f, Remaining);

	if (StainOverlay)
	{
		StainOverlay->SetRelativeScale3D(FVector(BaseOverlayScale.X * ScaleFactor, BaseOverlayScale.Y * ScaleFactor, BaseOverlayScale.Z));
	}

	FLinearColor DisplayColor = StainColor;
	if (bHintActive)
	{
		const float Pulse = 0.5f + 0.5f * FMath::Sin(HintPhase);
		DisplayColor = FMath::Lerp(StainColor, FLinearColor(0.95f, 0.78f, 0.36f, 1.0f), Pulse * 0.12f * Remaining);
	}
	const float Opacity = FMath::Sqrt(Remaining);

	if (OverlayMID)
	{
		OverlayMID->SetVectorParameterValue(TEXT("Color"), DisplayColor);
		OverlayMID->SetScalarParameterValue(TEXT("Opacity"), Opacity * 0.86f);
	}
	if (DecalMID)
	{
		DecalMID->SetScalarParameterValue(TEXT("Opacity"), Opacity);
		DecalMID->SetVectorParameterValue(TEXT("Color"), DisplayColor);
	}
}

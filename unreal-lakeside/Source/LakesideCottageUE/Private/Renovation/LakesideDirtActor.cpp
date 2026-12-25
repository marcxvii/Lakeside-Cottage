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
	return ScrubInternal(DeltaTime, ScrubSpeedMultiplier, false, FVector::ZeroVector, FVector::ZeroVector);
}

bool ALakesideDirtActor::ScrubAtWorldPoint(float DeltaTime, float ScrubSpeedMultiplier, const FVector& WorldHitPoint, const FVector& WorldHitNormal)
{
	return ScrubInternal(DeltaTime, ScrubSpeedMultiplier, true, WorldHitPoint, WorldHitNormal);
}

FVector ALakesideDirtActor::ProjectHitToSurface(const FVector& WorldHitPoint) const
{
	const FTransform ActorTransform = GetActorTransform();
	FVector Local = ActorTransform.InverseTransformPosition(WorldHitPoint);
	const float MarginX = FMath::Max(0.0f, StainExtent.X * 0.85f);
	const float MarginY = FMath::Max(0.0f, StainExtent.Y * 0.85f);
	Local.X = FMath::Clamp(Local.X, -MarginX, MarginX);
	Local.Y = FMath::Clamp(Local.Y, -MarginY, MarginY);
	Local.Z = 0.8f;
	return ActorTransform.TransformPosition(Local);
}

FVector ALakesideDirtActor::GetSurfaceCenterWorld() const
{
	return GetActorTransform().TransformPosition(FVector(0.0f, 0.0f, 0.8f));
}

void ALakesideDirtActor::SpawnScrubParticles(const FVector& WorldPoint, const FVector& WorldNormal, int32 Count, float Speed, float ParticleSize, const FLinearColor& Color)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->SpawnBurstParticles(WorldPoint + WorldNormal * 1.0f, WorldNormal, Color, Count, Speed, ParticleSize, 8.0f, 0.30f, 0.85f);
		}
	}
}

bool ALakesideDirtActor::ScrubInternal(float DeltaTime, float ScrubSpeedMultiplier, bool bHasHit, const FVector& WorldHitPoint, const FVector& WorldHitNormal)
{
	if (bIsCleaned)
	{
		return false;
	}

	if (bHasHit)
	{
		LastHitNormal = (WorldHitNormal.IsNearlyZero() || WorldHitNormal.ContainsNaN()) ? GetActorUpVector() : WorldHitNormal.GetSafeNormal();
		if (!LastHitNormal.IsNearlyZero())
		{
			const FVector SafeHitPoint = WorldHitPoint.ContainsNaN() ? GetActorLocation() : WorldHitPoint;
			LastHitPoint = ProjectHitToSurface(SafeHitPoint);
			bHasLastHitPoint = true;
		}
	}

	CleanProgress = FMath::Clamp(CleanProgress + (DeltaTime * ScrubSpeedMultiplier) / FMath::Max(0.2f, ScrubDuration), 0.0f, 1.0f);
	LastParticleAccum += DeltaTime;
	for (int32 BurstIndex = 0; LastParticleAccum >= 0.14f && BurstIndex < 3; ++BurstIndex)
	{
		LastParticleAccum -= 0.14f;
		const FVector ParticlePoint = bHasLastHitPoint ? LastHitPoint : GetSurfaceCenterWorld();
		const FVector ParticleNormal = bHasLastHitPoint ? LastHitNormal : GetActorUpVector();
		SpawnScrubParticles(ParticlePoint, ParticleNormal, 3, 55.0f, 2.0f, FLinearColor(0.76f, 0.85f, 0.90f, 1.0f));
	}
	if (LastParticleAccum >= 0.14f)
	{
		LastParticleAccum = 0.0f;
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
	LastParticleAccum = 0.0f;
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
		const FVector BurstPoint = bHasLastHitPoint ? LastHitPoint : GetSurfaceCenterWorld();
		const FVector BurstNormal = bHasLastHitPoint ? LastHitNormal : GetActorUpVector();
		SpawnScrubParticles(BurstPoint, BurstNormal, 6, 75.0f, 2.2f, FLinearColor(0.88f, 0.94f, 0.96f, 1.0f));
		if (UWorld* World = GetWorld())
		{
			if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
			{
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
	bHasLastHitPoint = false;
	LastHitPoint = FVector::ZeroVector;
	LastHitNormal = FVector::UpVector;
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

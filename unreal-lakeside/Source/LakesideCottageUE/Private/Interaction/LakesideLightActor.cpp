#include "Interaction/LakesideLightActor.h"
#include "Components/LightComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Light.h"
#include "Engine/World.h"
#include "LakesideCottageUE.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
float EaseSmoothStep(float T)
{
	T = FMath::Clamp(T, 0.0f, 1.0f);
	return T * T * (3.0f - 2.0f * T);
}
} // namespace

ALakesideLightActor::ALakesideLightActor()
{
	// Tick exists only while a fade/flip runs; it is disabled again at rest.
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	SwitchMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("SwitchMesh"));
	SwitchMesh->SetupAttachment(SceneRoot);
	SwitchMesh->SetCollisionProfileName(TEXT("BlockAll"));

	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
	if (CubeMesh.Succeeded())
	{
		SwitchMesh->SetStaticMesh(CubeMesh.Object);
		SwitchMesh->SetRelativeScale3D(FVector(0.03f, 0.09f, 0.14f));
	}

	static ConstructorHelpers::FObjectFinder<UMaterialInterface> BaseMat(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (BaseMat.Succeeded())
	{
		SwitchMesh->SetMaterial(0, BaseMat.Object);
	}

	// Panel front is local +X (3cm panel spans x -1.5..1.5). The rocker pivot sits on that
	// face and pitches about local Y; its pressed end seats into the panel like a real rocker.
	TogglePivot = CreateDefaultSubobject<USceneComponent>(TEXT("TogglePivot"));
	TogglePivot->SetupAttachment(SceneRoot);
	TogglePivot->SetRelativeLocation(FVector(1.5f, 0.0f, 0.0f));
	TogglePivot->SetRelativeRotation(FRotator(ToggleOnPitch, 0.0f, 0.0f));

	ToggleMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ToggleMesh"));
	ToggleMesh->SetupAttachment(TogglePivot);
	ToggleMesh->SetRelativeLocation(FVector(0.8f, 0.0f, 0.0f));
	ToggleMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ToggleMesh->SetCastShadow(true);
	if (CubeMesh.Succeeded())
	{
		ToggleMesh->SetStaticMesh(CubeMesh.Object);
		ToggleMesh->SetRelativeScale3D(FVector(0.016f, 0.055f, 0.095f));
	}
	if (BaseMat.Succeeded())
	{
		ToggleParentMaterial = BaseMat.Object;
		ToggleMesh->SetMaterial(0, BaseMat.Object);
	}

	OwnPointLight = CreateDefaultSubobject<UPointLightComponent>(TEXT("OwnPointLight"));
	OwnPointLight->SetupAttachment(SceneRoot);
	OwnPointLight->SetLightColor(FColor(255, 194, 128));
	OwnPointLight->SetAttenuationRadius(1000.0f);
	OwnPointLight->SetCastShadows(false);
	OwnPointLight->SetIntensity(0.0f);

	TurnOnPromptText = FText::FromString(TEXT("E 开灯"));
	TurnOffPromptText = FText::FromString(TEXT("E 关灯"));
}

void ALakesideLightActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	// Editor static view only: match the rocker to bStartOn without creating a dynamic material.
	CurrentTogglePitch = bStartOn ? ToggleOnPitch : ToggleOffPitch;
	CurrentIntensityFactor = bStartOn ? 1.0f : 0.0f;
	if (TogglePivot)
	{
		TogglePivot->SetRelativeRotation(FRotator(CurrentTogglePitch, 0.0f, 0.0f));
	}
}

void ALakesideLightActor::BeginPlay()
{
	Super::BeginPlay();
	EnsureCachedIntensities();

	if (ToggleParentMaterial)
	{
		// Runtime-only matte panel tint (map untouched): mid warm grey in linear values so the
		// carved rocker keeps its own darker/lighter silhouette instead of blowing out white.
		PanelMaterial = UMaterialInstanceDynamic::Create(ToggleParentMaterial, this);
		if (PanelMaterial && SwitchMesh)
		{
			PanelMaterial->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.20f, 0.18f, 0.155f, 1.0f));
			PanelMaterial->SetScalarParameterValue(TEXT("Roughness"), 0.8f);
			SwitchMesh->SetMaterial(0, PanelMaterial);
		}
		if (ToggleMesh)
		{
			ToggleMaterial = UMaterialInstanceDynamic::Create(ToggleParentMaterial, this);
			if (ToggleMaterial)
			{
				ToggleMaterial->SetScalarParameterValue(TEXT("Roughness"), 0.75f);
				ToggleMesh->SetMaterial(0, ToggleMaterial);
			}
		}
	}

	// Initial load lands directly on the target state; no entrance fade.
	SnapToState(bStartOn);
}

void ALakesideLightActor::EnsureCachedIntensities()
{
	if (CachedIntensities.Num() == ControlledLights.Num())
	{
		return;
	}

	CachedIntensities.Reset(ControlledLights.Num());
	for (const TObjectPtr<ALight>& LightActor : ControlledLights)
	{
		float Intensity = 40.0f;
		if (IsValid(LightActor))
		{
			if (const ULightComponent* Comp = LightActor->GetLightComponent())
			{
				Intensity = Comp->Intensity > 0.0f ? Comp->Intensity : 40.0f;
			}
		}
		CachedIntensities.Add(Intensity);
	}
}

FText ALakesideLightActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	return bIsOn ? TurnOffPromptText : TurnOnPromptText;
}

bool ALakesideLightActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return true;
}

void ALakesideLightActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	SetLightOn(!bIsOn);
}

void ALakesideLightActor::SetLightOn(bool bNewOn)
{
	EnsureCachedIntensities();

	if (bIsOn == bNewOn)
	{
		return;
	}

	// Start from the live values so a mid-fade reverse continues without a jump.
	FromIntensityFactor = CurrentIntensityFactor;
	ToIntensityFactor = bNewOn ? 1.0f : 0.0f;
	LightTransitionElapsed = 0.0f;
	LightTransitionDuration = LightFadeSeconds * FMath::Abs(ToIntensityFactor - FromIntensityFactor);
	bLightTransitioning = LightTransitionDuration > 0.001f;
	if (!bLightTransitioning)
	{
		CurrentIntensityFactor = ToIntensityFactor;
	}

	FromTogglePitch = CurrentTogglePitch;
	ToTogglePitch = bNewOn ? ToggleOnPitch : ToggleOffPitch;
	ToggleTransitionElapsed = 0.0f;
	ToggleTransitionDuration = ToggleFlipSeconds
		* FMath::Abs(ToTogglePitch - FromTogglePitch) / FMath::Abs(ToggleOffPitch - ToggleOnPitch);
	bToggleTransitioning = ToggleTransitionDuration > 0.001f;
	if (!bToggleTransitioning)
	{
		CurrentTogglePitch = ToTogglePitch;
	}

	bIsOn = bNewOn;
	ApplyIntensityFactor(CurrentIntensityFactor);
	UpdateToggleMaterial();

	if (bLightTransitioning || bToggleTransitioning)
	{
		SetActorTickEnabled(true);
	}
	else
	{
		SetActorTickEnabled(false);
	}

	UE_LOG(LogLakeside, Log, TEXT("Light %s -> %s"), *GetActorNameOrLabel(), bIsOn ? TEXT("On") : TEXT("Off"));
	if (UWorld* World = GetWorld())
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayLightSwitch(GetActorLocation());
		}
	}
	OnLightStateChanged.Broadcast(bIsOn);
}

void ALakesideLightActor::SetLightOnImmediate(bool bNewOn)
{
	EnsureCachedIntensities();
	SnapToState(bNewOn);
}

void ALakesideLightActor::SnapToState(bool bNewOn)
{
	bIsOn = bNewOn;
	CurrentIntensityFactor = bNewOn ? 1.0f : 0.0f;
	CurrentTogglePitch = bNewOn ? ToggleOnPitch : ToggleOffPitch;
	FromIntensityFactor = CurrentIntensityFactor;
	ToIntensityFactor = CurrentIntensityFactor;
	LightTransitionElapsed = 0.0f;
	LightTransitionDuration = 0.0f;
	bLightTransitioning = false;
	FromTogglePitch = CurrentTogglePitch;
	ToTogglePitch = CurrentTogglePitch;
	ToggleTransitionElapsed = 0.0f;
	ToggleTransitionDuration = 0.0f;
	bToggleTransitioning = false;
	SetActorTickEnabled(false);
	ApplyIntensityFactor(CurrentIntensityFactor);
	UpdateToggleMaterial();
}

void ALakesideLightActor::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	if (!bLightTransitioning && !bToggleTransitioning)
	{
		SetActorTickEnabled(false);
		return;
	}

	if (bLightTransitioning)
	{
		LightTransitionElapsed += DeltaSeconds;
		if (LightTransitionElapsed >= LightTransitionDuration)
		{
			CurrentIntensityFactor = ToIntensityFactor;
			bLightTransitioning = false;
		}
		else
		{
			const float Alpha = EaseSmoothStep(LightTransitionElapsed / LightTransitionDuration);
			CurrentIntensityFactor = FMath::Lerp(FromIntensityFactor, ToIntensityFactor, Alpha);
		}
	}

	if (bToggleTransitioning)
	{
		ToggleTransitionElapsed += DeltaSeconds;
		if (ToggleTransitionElapsed >= ToggleTransitionDuration)
		{
			CurrentTogglePitch = ToTogglePitch;
			bToggleTransitioning = false;
		}
		else
		{
			const float Alpha = EaseSmoothStep(ToggleTransitionElapsed / ToggleTransitionDuration);
			CurrentTogglePitch = FMath::Lerp(FromTogglePitch, ToTogglePitch, Alpha);
		}
	}

	if (TogglePivot)
	{
		TogglePivot->SetRelativeRotation(FRotator(CurrentTogglePitch, 0.0f, 0.0f));
	}

	ApplyIntensityFactor(CurrentIntensityFactor);
	UpdateToggleMaterial();

	if (!bLightTransitioning && !bToggleTransitioning)
	{
		// Endpoints above are exact assignments, so the final factor is 0 or 1 with no residue.
		SetActorTickEnabled(false);
	}
}

void ALakesideLightActor::ApplyIntensityFactor(float Factor)
{
	EnsureCachedIntensities();
	const bool bVisible = Factor > 0.001f;
	for (int32 Index = 0; Index < ControlledLights.Num(); ++Index)
	{
		ALight* LightActor = ControlledLights[Index];
		if (!IsValid(LightActor))
		{
			continue;
		}
		if (ULightComponent* Comp = LightActor->GetLightComponent())
		{
			const float TargetIntensity = CachedIntensities.IsValidIndex(Index)
				? Factor * CachedIntensities[Index]
				: 0.0f;
			Comp->SetIntensity(TargetIntensity);
			Comp->SetVisibility(bVisible, true);
		}
	}

	if (OwnPointLight)
	{
		OwnPointLight->SetIntensity(bUseOwnPointLight ? Factor * OwnLightIntensity : 0.0f);
		OwnPointLight->SetVisibility(bUseOwnPointLight && bVisible, true);
	}
}

void ALakesideLightActor::UpdateToggleMaterial()
{
	if (TogglePivot)
	{
		TogglePivot->SetRelativeRotation(FRotator(CurrentTogglePitch, 0.0f, 0.0f));
	}
	if (!ToggleMaterial)
	{
		return;
	}
	const float OnAmount = FMath::Clamp(1.0f - (CurrentTogglePitch - ToggleOnPitch) / (ToggleOffPitch - ToggleOnPitch), 0.0f, 1.0f);
	// Linear mid-tones on purpose: the old 0.95 on-colour and the pale plate both clipped to
	// dead white under the interior lights. Off is dark warm grey, on is muted warm ivory.
	const FLinearColor OnColor(0.40f, 0.33f, 0.25f, 1.0f);
	const FLinearColor OffColor(0.09f, 0.08f, 0.065f, 1.0f);
	const FLinearColor Color(
		FMath::Lerp(OffColor.R, OnColor.R, OnAmount),
		FMath::Lerp(OffColor.G, OnColor.G, OnAmount),
		FMath::Lerp(OffColor.B, OnColor.B, OnAmount),
		1.0f);
	ToggleMaterial->SetVectorParameterValue(TEXT("Color"), Color);
}

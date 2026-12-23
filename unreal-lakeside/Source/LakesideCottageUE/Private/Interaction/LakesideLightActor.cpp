#include "Interaction/LakesideLightActor.h"
#include "Components/LightComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Light.h"
#include "LakesideCottageUE.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Materials/MaterialInterface.h"
#include "UObject/ConstructorHelpers.h"

ALakesideLightActor::ALakesideLightActor()
{
	PrimaryActorTick.bCanEverTick = false;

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

	OwnPointLight = CreateDefaultSubobject<UPointLightComponent>(TEXT("OwnPointLight"));
	OwnPointLight->SetupAttachment(SceneRoot);
	OwnPointLight->SetLightColor(FColor(255, 194, 128));
	OwnPointLight->SetAttenuationRadius(1000.0f);
	OwnPointLight->SetCastShadows(false);
	OwnPointLight->SetIntensity(0.0f);

	TurnOnPromptText = FText::FromString(TEXT("E 开灯"));
	TurnOffPromptText = FText::FromString(TEXT("E 关灯"));
}

void ALakesideLightActor::BeginPlay()
{
	Super::BeginPlay();
	EnsureCachedIntensities();
	bIsOn = bStartOn;
	ApplyLightState();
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

	bIsOn = bNewOn;
	ApplyLightState();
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

void ALakesideLightActor::ApplyLightState()
{
	EnsureCachedIntensities();
	for (int32 Index = 0; Index < ControlledLights.Num(); ++Index)
	{
		ALight* LightActor = ControlledLights[Index];
		if (!IsValid(LightActor))
		{
			continue;
		}
		if (ULightComponent* Comp = LightActor->GetLightComponent())
		{
			const float TargetIntensity = (bIsOn && CachedIntensities.IsValidIndex(Index))
				? CachedIntensities[Index]
				: 0.0f;
			Comp->SetIntensity(TargetIntensity);
			Comp->SetVisibility(bIsOn, true);
		}
	}

	if (OwnPointLight)
	{
		OwnPointLight->SetIntensity((bIsOn && bUseOwnPointLight) ? OwnLightIntensity : 0.0f);
		OwnPointLight->SetVisibility(bIsOn && bUseOwnPointLight, true);
	}
}

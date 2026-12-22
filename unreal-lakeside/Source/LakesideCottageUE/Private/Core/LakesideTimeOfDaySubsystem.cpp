#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Engine/DirectionalLight.h"
#include "Engine/ExponentialHeightFog.h"
#include "Engine/PointLight.h"
#include "Engine/SkyLight.h"
#include "EngineUtils.h"
#include "LakesideCottageUE.h"

namespace
{
	struct FLakesideLightPresetValues
	{
		FRotator SunRotation;
		float SunIntensity;
		FColor SunColor;
		float SkyIntensity;
		FColor SkyColor;
		float FogDensity;
		FLinearColor FogInscattering;
		float WarmLampMultiplier;
	};

	FLakesideLightPresetValues GetPresetValues(ELakesideTimePreset Preset)
	{
		switch (Preset)
		{
		case ELakesideTimePreset::Dusk:
			return {
				FRotator(-8.5f, 22.0f, 0.0f),
				3.4f,
				FColor(255, 168, 102, 255),
				1.35f,
				FColor(196, 178, 210, 255),
				0.0042f,
				FLinearColor(0.42f, 0.28f, 0.22f, 1.0f),
				1.65f
			};

		case ELakesideTimePreset::BlueHour:
			return {
				FRotator(-2.5f, 118.0f, 0.0f),
				0.55f,
				FColor(128, 164, 225, 255),
				0.72f,
				FColor(112, 148, 218, 255),
				0.0052f,
				FLinearColor(0.08f, 0.13f, 0.24f, 1.0f),
				2.35f
			};

		case ELakesideTimePreset::Day:
		default:
			return {
				FRotator(-34.0f, 44.0f, 0.0f),
				5.2f,
				FColor(255, 242, 224, 255),
				2.0f,
				FColor(218, 232, 255, 255),
				0.0022f,
				FLinearColor(0.52f, 0.65f, 0.80f, 1.0f),
				0.0f
			};
		}
	}
}

FText ULakesideTimeOfDaySubsystem::GetPresetDisplayName(ELakesideTimePreset Preset)
{
	switch (Preset)
	{
	case ELakesideTimePreset::Dusk:
		return FText::FromString(TEXT("黄昏"));
	case ELakesideTimePreset::BlueHour:
		return FText::FromString(TEXT("蓝调暮夜"));
	case ELakesideTimePreset::Day:
	default:
		return FText::FromString(TEXT("白天"));
	}
}

void ULakesideTimeOfDaySubsystem::ApplyPreset(ELakesideTimePreset Preset)
{
	ApplyPresetInternal(Preset, true);
}

void ULakesideTimeOfDaySubsystem::CyclePreset()
{
	ELakesideTimePreset Next = ELakesideTimePreset::Day;
	switch (CurrentPreset)
	{
	case ELakesideTimePreset::Day:
		Next = ELakesideTimePreset::Dusk;
		break;
	case ELakesideTimePreset::Dusk:
		Next = ELakesideTimePreset::BlueHour;
		break;
	case ELakesideTimePreset::BlueHour:
	default:
		Next = ELakesideTimePreset::Day;
		break;
	}
	ApplyPresetInternal(Next, true);
}

void ULakesideTimeOfDaySubsystem::ApplyPresetInternal(ELakesideTimePreset Preset, bool bBroadcast)
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	CurrentPreset = Preset;
	const FLakesideLightPresetValues Values = GetPresetValues(Preset);
	// The far-shore shed lamp is the Horizon Beacon: it stays dark until the
	// commission is delivered, whatever the time preset does to other lamps.
	ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>();
	const bool bBeaconLit = SaveSub && SaveSub->IsBeaconLit();

	for (TActorIterator<AActor> It(World); It; ++It)
	{
		AActor* Actor = *It;
		if (!IsValid(Actor))
		{
			continue;
		}

		FString Label = Actor->GetActorNameOrLabel();
		for (FName Tag : Actor->Tags)
		{
			if (Tag.ToString().StartsWith(TEXT("TrailLamp_Light_")) || Tag == TEXT("PorchLight") || Tag == TEXT("ShedLight_Main"))
			{
				Label = Tag.ToString();
				break;
			}
		}
		if (Label == TEXT("Sun_Main"))
		{
			Actor->SetActorRotation(Values.SunRotation);
			if (UDirectionalLightComponent* SunComp = Actor->FindComponentByClass<UDirectionalLightComponent>())
			{
				SunComp->SetIntensity(Values.SunIntensity);
				SunComp->SetLightColor(FLinearColor(Values.SunColor));
				SunComp->MarkRenderStateDirty();
			}
		}
		else if (Label == TEXT("SkyLight_Main"))
		{
			if (USkyLightComponent* SkyComp = Actor->FindComponentByClass<USkyLightComponent>())
			{
				SkyComp->SetIntensity(Values.SkyIntensity);
				SkyComp->SetLightColor(FLinearColor(Values.SkyColor));
				SkyComp->RecaptureSky();
			}
		}
		else if (Label == TEXT("Fog_Main"))
		{
			if (UExponentialHeightFogComponent* FogComp = Actor->FindComponentByClass<UExponentialHeightFogComponent>())
			{
				FogComp->SetFogDensity(Values.FogDensity);
				FogComp->SetFogInscatteringColor(Values.FogInscattering);
			}
		}
		else if (Label.StartsWith(TEXT("TrailLamp_Light_")) || Label == TEXT("PorchLight") || Label.StartsWith(TEXT("ShedLight_")))
		{
			if (UPointLightComponent* LampComp = Actor->FindComponentByClass<UPointLightComponent>())
			{
				if (Label.StartsWith(TEXT("ShedLight_")))
				{
					LampComp->SetIntensity(bBeaconLit ? 12.0f * FMath::Max(Values.WarmLampMultiplier, 0.55f) : 0.0f);
				}
				else
				{
					const float BaseIntensity = Label.StartsWith(TEXT("TrailLamp_Light_")) ? 3.0f : 9.0f;
					LampComp->SetIntensity(BaseIntensity * Values.WarmLampMultiplier);
				}
			}
		}
	}

	UE_LOG(LogLakeside, Log, TEXT("TimeOfDay preset applied: %s"), *GetPresetDisplayName(Preset).ToString());

	if (bBroadcast)
	{
		OnTimePresetChanged.Broadcast(Preset, GetPresetDisplayName(Preset));
	}
}

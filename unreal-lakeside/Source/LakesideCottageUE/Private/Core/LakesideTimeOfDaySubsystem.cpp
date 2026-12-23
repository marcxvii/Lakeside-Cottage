#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Engine/DirectionalLight.h"
#include "Engine/ExponentialHeightFog.h"
#include "Engine/PointLight.h"
#include "Engine/PostProcessVolume.h"
#include "Engine/SkyLight.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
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
		float BaseExposureBias;
		float ExposureMinLegacy;
		float ExposureMaxLegacy;
		float ExposureMinEV100;
		float ExposureMaxEV100;
	};

	FLakesideLightPresetValues GetPresetValues(ELakesideTimePreset Preset)
	{
		switch (Preset)
		{
		case ELakesideTimePreset::Dusk:
			return {
				FRotator(-10.0f, 22.0f, 0.0f),
				3.6f,
				FColor(255, 178, 118, 255),
				1.65f,
				FColor(202, 184, 214, 255),
				0.0036f,
				FLinearColor(0.42f, 0.28f, 0.22f, 1.0f),
				1.65f,
				0.10f,
				0.07f, 1.80f,
				0.0f, 13.0f
			};

		case ELakesideTimePreset::BlueHour:
			return {
				FRotator(-3.0f, 118.0f, 0.0f),
				0.65f,
				FColor(136, 172, 232, 255),
				0.95f,
				FColor(122, 158, 224, 255),
				0.0044f,
				FLinearColor(0.09f, 0.14f, 0.26f, 1.0f),
				2.35f,
				0.40f,
				0.05f, 1.40f,
				-1.0f, 11.5f
			};

		case ELakesideTimePreset::Day:
		default:
			// Lower sun-to-sky contrast (Sky 2.6 vs Sun 4.8) so deep pine canopy &
			// shed interiors stay naturally bright while sunlit sea/lake never blow out.
			return {
				FRotator(-40.0f, 118.0f, 0.0f),
				4.8f,
				FColor(255, 244, 226, 255),
				2.6f,
				FColor(218, 234, 255, 255),
				0.0018f,
				FLinearColor(0.50f, 0.62f, 0.76f, 1.0f),
				0.0f,
				0.10f,
				0.09f, 2.20f,
				0.5f, 14.5f
			};
		}
	}
}

void ULakesideTimeOfDaySubsystem::OnWorldBeginPlay(UWorld& InWorld)
{
	Super::OnWorldBeginPlay(InWorld);
	if (ULakesideSaveGameSubsystem* SaveSub = InWorld.GetSubsystem<ULakesideSaveGameSubsystem>())
	{
		BrightnessOffsetEV = SaveSub->GetBrightnessOffsetEV();
		ContrastScale = SaveSub->GetContrastScale();
	}
	ApplyPresetInternal(CurrentPreset, false);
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

void ULakesideTimeOfDaySubsystem::AdjustBrightness(float DeltaEV)
{
	BrightnessOffsetEV = FMath::Clamp(BrightnessOffsetEV + DeltaEV, -1.5f, 1.0f);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
		{
			SaveSub->SetBrightnessOffsetEV(BrightnessOffsetEV, true);
		}
		ApplyPostProcess(World, CurrentPreset);
	}
	OnDisplaySettingsChanged.Broadcast(BrightnessOffsetEV, ContrastScale);
}

void ULakesideTimeOfDaySubsystem::AdjustContrast(float Delta)
{
	ContrastScale = FMath::Clamp(ContrastScale + Delta, 0.90f, 1.20f);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
		{
			SaveSub->SetContrastScale(ContrastScale, true);
		}
		ApplyPostProcess(World, CurrentPreset);
	}
	OnDisplaySettingsChanged.Broadcast(BrightnessOffsetEV, ContrastScale);
}

void ULakesideTimeOfDaySubsystem::ResetDisplaySettings()
{
	BrightnessOffsetEV = 0.0f;
	ContrastScale = 1.04f;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>())
		{
			SaveSub->SetBrightnessOffsetEV(BrightnessOffsetEV, false);
			SaveSub->SetContrastScale(ContrastScale, true);
		}
		ApplyPostProcess(World, CurrentPreset);
	}
	OnDisplaySettingsChanged.Broadcast(BrightnessOffsetEV, ContrastScale);
}

void ULakesideTimeOfDaySubsystem::ApplyPostProcess(UWorld* World, ELakesideTimePreset Preset)
{
	if (!World)
	{
		return;
	}

	const FLakesideLightPresetValues Values = GetPresetValues(Preset);
	const IConsoleVariable* ExtendCVar = IConsoleManager::Get().FindConsoleVariable(TEXT("r.DefaultFeature.AutoExposure.ExtendDefaultLuminanceRange"));
	const bool bEV100 = ExtendCVar && ExtendCVar->GetInt() != 0;

	for (TActorIterator<APostProcessVolume> It(World); It; ++It)
	{
		APostProcessVolume* PPV = *It;
		if (!IsValid(PPV) || !PPV->bUnbound)
		{
			continue;
		}
		FPostProcessSettings& S = PPV->Settings;
		// Always keep auto histogram exposure (AEM_MANUAL + bias caused near-black viewports in PIE).
		S.bOverride_AutoExposureMethod = true;
		S.AutoExposureMethod = EAutoExposureMethod::AEM_Histogram;

		// Tight, calm exposure range so forest shade -> open sea/lake never flashbangs.
		S.bOverride_AutoExposureMinBrightness = true;
		S.bOverride_AutoExposureMaxBrightness = true;
		S.AutoExposureMinBrightness = bEV100 ? Values.ExposureMinEV100 : Values.ExposureMinLegacy;
		S.AutoExposureMaxBrightness = bEV100 ? Values.ExposureMaxEV100 : Values.ExposureMaxLegacy;

		// Fast upward and downward adaptation prevents multi-second flashbangs
		// when turning from pine shade toward the open sea or emerging onto the lake.
		S.bOverride_AutoExposureSpeedUp = true;
		S.AutoExposureSpeedUp = 12.0f;
		S.bOverride_AutoExposureSpeedDown = true;
		S.AutoExposureSpeedDown = 8.0f;

		S.bOverride_AutoExposureLowPercent = true;
		S.AutoExposureLowPercent = 55.0f;
		S.bOverride_AutoExposureHighPercent = true;
		S.AutoExposureHighPercent = 92.0f;

		S.bOverride_AutoExposureBias = true;
		S.AutoExposureBias = Values.BaseExposureBias + BrightnessOffsetEV;

		S.bOverride_BloomIntensity = true;
		S.BloomIntensity = 0.08f;

		S.bOverride_ColorContrast = true;
		S.ColorContrast = FVector4(ContrastScale, ContrastScale, ContrastScale, 1.0f);

		// Subtle lift in shadow tones keeps pine bark and forest paths readable
		// without blowing out sunlit ocean or lake water.
		S.bOverride_ColorGammaShadows = true;
		S.ColorGammaShadows = FVector4(1.06f, 1.06f, 1.06f, 1.0f);

		S.bOverride_ColorSaturation = true;
		S.ColorSaturation = FVector4(0.96f, 0.96f, 0.96f, 1.0f);

		S.bOverride_VignetteIntensity = true;
		S.VignetteIntensity = 0.16f;
		break;
	}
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

	ApplyPostProcess(World, Preset);

	UE_LOG(LogLakeside, Log, TEXT("TimeOfDay preset applied: %s (biasOffset=%.2f contrast=%.2f)"),
		*GetPresetDisplayName(Preset).ToString(), BrightnessOffsetEV, ContrastScale);

	if (bBroadcast)
	{
		OnTimePresetChanged.Broadcast(Preset, GetPresetDisplayName(Preset));
	}
}

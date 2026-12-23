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
				FRotator(-8.5f, 22.0f, 0.0f),
				3.4f,
				FColor(255, 168, 102, 255),
				1.30f,
				FColor(196, 178, 210, 255),
				0.0038f,
				FLinearColor(0.40f, 0.27f, 0.21f, 1.0f),
				1.65f,
				0.05f,
				0.30f, 1.75f,
				0.5f, 13.0f
			};

		case ELakesideTimePreset::BlueHour:
			return {
				FRotator(-2.5f, 118.0f, 0.0f),
				0.60f,
				FColor(128, 164, 225, 255),
				0.76f,
				FColor(112, 148, 218, 255),
				0.0046f,
				FLinearColor(0.08f, 0.13f, 0.24f, 1.0f),
				2.35f,
				0.35f,
				0.22f, 1.35f,
				-0.5f, 11.5f
			};

		case ELakesideTimePreset::Day:
		default:
			return {
				FRotator(-34.0f, 44.0f, 0.0f),
				5.6f,
				FColor(255, 242, 222, 255),
				1.68f,
				FColor(216, 232, 252, 255),
				0.0020f,
				FLinearColor(0.50f, 0.62f, 0.76f, 1.0f),
				0.0f,
				-0.08f,
				0.38f, 1.75f,
				1.5f, 14.5f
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

		// Fast upward adaptation clears bright transitions in ~0.25s instead of 2-3s.
		S.bOverride_AutoExposureSpeedUp = true;
		S.AutoExposureSpeedUp = 8.0f;
		S.bOverride_AutoExposureSpeedDown = true;
		S.AutoExposureSpeedDown = 4.0f;

		S.bOverride_AutoExposureLowPercent = true;
		S.AutoExposureLowPercent = 65.0f;
		S.bOverride_AutoExposureHighPercent = true;
		S.AutoExposureHighPercent = 96.0f;

		S.bOverride_AutoExposureBias = true;
		S.AutoExposureBias = Values.BaseExposureBias + BrightnessOffsetEV;

		S.bOverride_BloomIntensity = true;
		S.BloomIntensity = 0.12f;

		S.bOverride_ColorContrast = true;
		S.ColorContrast = FVector4(ContrastScale, ContrastScale, ContrastScale, 1.0f);

		S.bOverride_ColorSaturation = true;
		S.ColorSaturation = FVector4(0.96f, 0.96f, 0.96f, 1.0f);

		S.bOverride_VignetteIntensity = true;
		S.VignetteIntensity = 0.28f;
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

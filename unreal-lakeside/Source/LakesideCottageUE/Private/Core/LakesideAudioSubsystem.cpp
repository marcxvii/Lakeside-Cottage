#include "Core/LakesideAudioSubsystem.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/AudioComponent.h"
#include "Components/PointLightComponent.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Engine/Engine.h"
#include "Engine/World.h"
#include "Engine/HitResult.h"
#include "GameFramework/PlayerController.h"
#include "EngineUtils.h"
#include "GameFramework/Pawn.h"
#include "Interaction/LakesideDoorActor.h"
#include "Kismet/GameplayStatics.h"
#include "LakesideCottageUE.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Sound/SoundBase.h"

namespace
{
	const TCHAR* AudioAssetPrefix = TEXT("/Game/Audio/");

	const FVector ExtentHomeInterior = FVector(410.0, 590.0, 180.0);
	const FVector CenterHomeInterior = FVector(0.0, 0.0, 210.0);
}

void ULakesideAudioSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	// Headless QA: -LakesideDiag runs a timed outdoor -> forced-indoor -> outdoor
	// diagnostic sequence so logs carry measured component parameters (see DiagTicker).
	if (FParse::Param(FCommandLine::Get(), TEXT("LakesideDiag")))
	{
		DiagTickerHandle = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &ULakesideAudioSubsystem::DiagTicker));
		UE_LOG(LogLakeside, Log, TEXT("M5 Audio: -LakesideDiag sequence scheduled"));
	}
}

void ULakesideAudioSubsystem::Deinitialize()
{
	if (DiagTickerHandle.IsValid())
	{
		FTSTicker::GetCoreTicker().RemoveTicker(DiagTickerHandle);
		DiagTickerHandle.Reset();
	}
	for (UAudioComponent* Comp : AmbientLoops)
	{
		if (IsValid(Comp))
		{
			Comp->Stop();
			Comp->DestroyComponent();
		}
	}
	AmbientLoops.Reset();
	OccludedLoops.Reset();
	WindLoop = nullptr;
	FireplaceLoop = nullptr;
	CreekLoop = nullptr;
	CricketLoop = nullptr;
	SoundCache.Reset();
	SoundMissNames.Reset();
	BirdSounds.Reset();
	CreakSounds.Reset();
	TrackedDoors.Reset();
	ExteriorDoors.Reset();
	FireplaceLightComp = nullptr;
	bAudioInitialized = false;
	Super::Deinitialize();
}

bool ULakesideAudioSubsystem::IsTickable() const
{
	UWorld* World = GetWorld();
	return World && (World->IsGameWorld() || World->WorldType == EWorldType::PIE) && !IsRunningDedicatedServer();
}

USoundBase* ULakesideAudioSubsystem::LoadSound(const FString& ShortName)
{
	if (const TObjectPtr<USoundBase>* Found = SoundCache.Find(ShortName))
	{
		return *Found;
	}
	if (SoundMissNames.Contains(ShortName))
	{
		return nullptr;
	}
	USoundBase* Loaded = LoadObject<USoundBase>(nullptr, *(FString(AudioAssetPrefix) + ShortName + TEXT(".") + ShortName));
	if (Loaded)
	{
		SoundCache.Add(ShortName, Loaded);
	}
	else
	{
		SoundMissNames.Add(ShortName);
		UE_LOG(LogLakeside, Warning, TEXT("M5 Audio: sound asset not found, caching miss: %s"), *ShortName);
	}
	return Loaded;
}

bool ULakesideAudioSubsystem::IsFireplaceLit() const
{
	// No light found in the world: assume lit (legacy behaviour, flames stay on).
	const UPointLightComponent* Light = FireplaceLightComp.Get();
	return !Light || Light->Intensity > 5.0f;
}

float ULakesideAudioSubsystem::ReadLowPassHz(const UAudioComponent* Comp)
{
	return (Comp && IsValid(Comp)) ? Comp->LowPassFilterFrequency : 0.0f;
}

USoundBase* ULakesideAudioSubsystem::PickRandomSound(const TArray<TObjectPtr<USoundBase>>& Arr) const
{
	TArray<USoundBase*> Valid;
	for (USoundBase* S : Arr)
	{
		if (S)
		{
			Valid.Add(S);
		}
	}
	return Valid.Num() > 0 ? Valid[FMath::RandRange(0, Valid.Num() - 1)] : nullptr;
}

void ULakesideAudioSubsystem::ConfigureSpatial(UAudioComponent* Comp, bool bSpatialize, float FalloffCm)
{
	if (!IsValid(Comp))
	{
		return;
	}
	FSoundAttenuationSettings Atten;
	Atten.bAttenuate = true;
	Atten.bSpatialize = bSpatialize;
	Atten.AttenuationShape = EAttenuationShape::Sphere;
	Atten.FalloffDistance = FMath::Max(100.0f, FalloffCm);
	Atten.FalloffMode = ENaturalSoundFalloffMode::Continues;
	Comp->SetOverrideAttenuation(true);
	Comp->SetAttenuationOverrides(Atten);
}

UAudioComponent* ULakesideAudioSubsystem::SpawnLoop2D(USoundBase* Sound, float Volume, bool bSpatialize, FVector Location, float FalloffCm)
{
	UWorld* World = GetWorld();
	if (!World || !Sound)
	{
		return nullptr;
	}
	UAudioComponent* Comp = bSpatialize
		? UGameplayStatics::SpawnSoundAtLocation(World, Sound, Location, FRotator::ZeroRotator, Volume, 1.0f, 0.0f, nullptr, nullptr, false)
		: UGameplayStatics::SpawnSound2D(World, Sound, Volume, 1.0f, 0.0f, nullptr, false, false);
	if (!IsValid(Comp))
	{
		return nullptr;
	}
	if (bSpatialize)
	{
		ConfigureSpatial(Comp, true, FalloffCm);
	}
	// Every bed gets the low-pass stage; UpdateAmbientMix drives the frequency
	// (fireplace is pinned back to 18000 Hz there because it is an indoor source).
	// NB: UAudioComponent::SetLowPassFilterFrequency/Enabled only send commands
	// to *active* sounds — they do not store the properties, and before Play()
	// there is no active sound to receive them. Set the properties directly so
	// voices created by Play() (and any later restart) inherit the filter, then
	// also call the setters for already-active voices.
	Comp->bEnableLowPassFilter = true;
	Comp->LowPassFilterFrequency = 18000.0f;
	Comp->SetLowPassFilterEnabled(true);
	Comp->SetLowPassFilterFrequency(18000.0f);
	Comp->Play();
	AmbientLoops.Add(Comp);
	return Comp;
}

UAudioComponent* ULakesideAudioSubsystem::PlayOneShot2D(USoundBase* Sound, float Volume, float Pitch)
{
	UWorld* World = GetWorld();
	if (!World || !Sound || !World->IsGameWorld())
	{
		return nullptr;
	}
	PlayedOneShotCount++;
	return UGameplayStatics::SpawnSound2D(World, Sound, Volume, Pitch, 0.0f, nullptr, false, true);
}

UAudioComponent* ULakesideAudioSubsystem::PlayOneShotAt(USoundBase* Sound, FVector Location, float Volume, float FalloffCm, float Pitch)
{
	UWorld* World = GetWorld();
	if (!World || !Sound || !World->IsGameWorld())
	{
		return nullptr;
	}
	PlayedOneShotCount++;
	UAudioComponent* Comp = UGameplayStatics::SpawnSoundAtLocation(World, Sound, Location, FRotator::ZeroRotator, Volume, Pitch, 0.0f, nullptr, nullptr, true);
	if (IsValid(Comp))
	{
		ConfigureSpatial(Comp, true, FalloffCm);
	}
	return Comp;
}

void ULakesideAudioSubsystem::RefreshAnchors()
{
	TrackedDoors.Reset();
	ExteriorDoors.Reset();
	ExteriorDoorMatchSource = TEXT("none");
	int32 MatchPriority = 0; // 1=tag, 2=label, 3=coordinate fallback; keeps the strongest signal across doors

	for (TActorIterator<ALakesideDoorActor> It(GetWorld()); It; ++It)
	{
		ALakesideDoorActor* Door = *It;
		if (!IsValid(Door))
		{
			continue;
		}
		TrackedDoors.Add(Door);

		// Exterior shell doors (Door_Front / Door_Back) by strongest available signal:
		// actor tag (future map rebuilds) > editor label (PIE/editor) > world coordinate
		// fallback (packaged builds strip labels). Interior room doors never seal the house.
		int32 Priority = 0;
		if (Door->ActorHasTag(TEXT("ExteriorDoor")))
		{
			Priority = 1;
		}
		else
		{
			const FString Label = Door->GetActorNameOrLabel().ToLower();
			if (Label.Contains(TEXT("door_front")) || Label.Contains(TEXT("door_back")))
			{
				Priority = 2;
			}
			else
			{
				const FVector DoorLoc = Door->GetActorLocation();
				const bool bFront = FVector::DistSquared(DoorLoc, FVector(-410.0, -72.0, 37.0)) < FMath::Square(80.0);
				const bool bBack = FVector::DistSquared(DoorLoc, FVector(410.0, 544.0, 37.0)) < FMath::Square(80.0);
				if (bFront || bBack)
				{
					Priority = 3;
				}
			}
		}
		if (Priority > 0)
		{
			ExteriorDoors.Add(Door);
			if (MatchPriority == 0 || Priority < MatchPriority)
			{
				MatchPriority = Priority;
			}
		}
	}
	ExteriorDoorMatchSource = (MatchPriority == 1) ? TEXT("tag") : (MatchPriority == 2) ? TEXT("label") : (MatchPriority == 3) ? TEXT("coordinate") : TEXT("none");
	if (ExteriorDoors.Num() > 0)
	{
		UE_LOG(LogLakeside, Log, TEXT("M5 Audio: tracked %d doors, exterior %d identified via %s"), TrackedDoors.Num(), ExteriorDoors.Num(), *ExteriorDoorMatchSource);
		if (MatchPriority == 3)
		{
			UE_LOG(LogLakeside, Warning, TEXT("M5 Audio: exterior doors matched by world coordinates only; rebuild the map with ExteriorDoor tags or occlusion will silently break if doors move"));
		}
	}

	// Fireplace light anchor (drives fireplace loop on/off): tag first, then the known hearth spot.
	FireplaceLightComp = nullptr;
	for (TActorIterator<AActor> It(GetWorld()); It; ++It)
	{
		AActor* Actor = *It;
		if (!IsValid(Actor))
		{
			continue;
		}
		const FVector Loc = Actor->GetActorLocation();
		if (Actor->ActorHasTag(TEXT("CABIN_Light_Fireplace")) || FVector::DistSquared(Loc, FireplaceLocation) < FMath::Square(50.0))
		{
			if (UPointLightComponent* PL = Actor->FindComponentByClass<UPointLightComponent>())
			{
				FireplaceLightComp = PL;
				break;
			}
		}
	}
}

void ULakesideAudioSubsystem::UpdateOcclusion(float DeltaTime)
{
	// Exterior doors may spawn late or sit >80cm from the fallback coordinates;
	// keep retrying (throttled) until at least one exterior door is identified.
	DoorRefreshTimerSec -= DeltaTime;
	if (ExteriorDoors.Num() == 0 && DoorRefreshTimerSec <= 0.0f)
	{
		RefreshAnchors();
		DoorRefreshTimerSec = 1.0f;
	}

	float OpenSum = 0.0f;
	int32 OpenCount = 0;
	for (const TWeakObjectPtr<ALakesideDoorActor>& W : ExteriorDoors)
	{
		const ALakesideDoorActor* Door = W.Get();
		if (IsValid(Door))
		{
			OpenCount++;
			OpenSum += Door->IsOpen() ? 1.0f : 0.0f;
		}
	}
	CachedDoorOpenFraction = OpenCount > 0 ? OpenSum / static_cast<float>(OpenCount) : 0.0f;

	UWorld* World = GetWorld();
	APlayerController* PC = World ? World->GetFirstPlayerController() : nullptr;
	APawn* Pawn = PC ? PC->GetPawn() : nullptr;
	if (Pawn)
	{
		const FVector P = Pawn->GetActorLocation();
		const FVector D = (P - CenterHomeInterior).GetAbs();
		bCachedIndoors = (D.X <= ExtentHomeInterior.X) && (D.Y <= ExtentHomeInterior.Y) && (D.Z <= ExtentHomeInterior.Z);
	}

	// Target indoor factor: inside closed house = 1.0, inside with exterior door open = ~0.55, outside = 0.0
	// QA override (-LakesideDiag / SetForcedIndoorWeight) wins over pawn position when set.
	const float TargetIndoor = (ForcedIndoorWeight >= 0.0f) ? ForcedIndoorWeight
		: (bCachedIndoors ? (1.0f - 0.45f * CachedDoorOpenFraction) : 0.0f);
	CurrentIndoorWeight = FMath::FInterpTo(CurrentIndoorWeight, TargetIndoor, DeltaTime, 3.2f);
	// Single occlusion curve for every exterior loop (wind, surf, creek, crickets).
	CurrentAmbientCutoffHz = FMath::Lerp(18000.0f, 650.0f, FMath::Clamp(CurrentIndoorWeight, 0.0f, 1.0f));
}

void ULakesideAudioSubsystem::UpdateAmbientMix(float DeltaTime)
{
	AmbientMixTimer -= DeltaTime;
	if (AmbientMixTimer > 0.0f)
	{
		return;
	}
	AmbientMixTimer = 0.08f;

	const float Indoor = FMath::Clamp(CurrentIndoorWeight, 0.0f, 1.0f);

	// One cutoff for every exterior bed — spatial surf/creek muffle exactly like
	// the 2D wind bed. (Previously surf was set twice per update and the second
	// creek loop was never registered, so most spatial beds barely muffled.)
	for (UAudioComponent* Comp : OccludedLoops)
	{
		if (IsValid(Comp))
		{
			Comp->LowPassFilterFrequency = CurrentAmbientCutoffHz;
			Comp->SetLowPassFilterFrequency(CurrentAmbientCutoffHz);
		}
	}

	// The 2D wind bed also ducks indoors (never fully silent).
	if (IsValid(WindLoop))
	{
		WindLoop->SetVolumeMultiplier(FMath::Lerp(0.42f, 0.08f, Indoor));
	}

	// Crickets are a night bed: silent by day, present at dusk/blue hour, ducked indoors.
	if (IsValid(CricketLoop))
	{
		const UWorld* World = GetWorld();
		const ULakesideTimeOfDaySubsystem* TimeSub = World ? World->GetSubsystem<ULakesideTimeOfDaySubsystem>() : nullptr;
		const ELakesideTimePreset Preset = TimeSub ? TimeSub->GetCurrentPreset() : ELakesideTimePreset::BlueHour;
		const float BaseVol = (Preset == ELakesideTimePreset::Day) ? 0.0f : (Preset == ELakesideTimePreset::Dusk) ? 0.20f : 0.34f;
		const float TargetVol = BaseVol * FMath::Lerp(1.0f, 0.25f, Indoor);
		// UpdateAmbientMix is throttled to 0.08s steps; use that step (not the frame
		// DeltaTime) so the 1.5/s smoothing rate means what it says.
		CricketVolCurrent = FMath::FInterpTo(CricketVolCurrent, TargetVol, 0.08f, 1.5f);
		CricketLoop->SetVolumeMultiplier(CricketVolCurrent);
	}

	if (IsValid(FireplaceLoop))
	{
		// Hearth stays warm and clear indoors, attenuated naturally outside;
		// switching the hearth light off silences the crackle with the flames.
		FireplaceLoop->LowPassFilterFrequency = 18000.0f;
		FireplaceLoop->SetLowPassFilterFrequency(18000.0f);
		FireplaceLoop->SetVolumeMultiplier(IsFireplaceLit() ? 0.62f : 0.0f);
	}
}

void ULakesideAudioSubsystem::UpdateRandomOneShots(float DeltaTime)
{
	UWorld* World = GetWorld();
	APlayerController* PC = World ? World->GetFirstPlayerController() : nullptr;
	APawn* Pawn = PC ? PC->GetPawn() : nullptr;
	if (!Pawn)
	{
		return;
	}
	const FVector P = Pawn->GetActorLocation();

	BirdTimerSec -= DeltaTime;
	if (BirdTimerSec <= 0.0f)
	{
		BirdTimerSec = FMath::FRandRange(11.0f, 26.0f);
		if (!bCachedIndoors || CachedDoorOpenFraction > 0.4f)
		{
			const float Yaw = FMath::FRandRange(-180.0f, 180.0f);
			const FVector Offset(FMath::Cos(FMath::DegreesToRadians(Yaw)) * 1600.0f, FMath::Sin(FMath::DegreesToRadians(Yaw)) * 1600.0f, FMath::FRandRange(500.0f, 950.0f));
			PlayOneShotAt(PickRandomSound(BirdSounds), P + Offset, FMath::Lerp(0.55f, 0.2f, CurrentIndoorWeight), 5200.0f, FMath::FRandRange(0.93f, 1.08f));
		}
	}

	CreakTimerSec -= DeltaTime;
	if (CreakTimerSec <= 0.0f)
	{
		CreakTimerSec = FMath::FRandRange(38.0f, 75.0f);
		if (bCachedIndoors && !CreakSounds.IsEmpty())
		{
			PlayOneShotAt(PickRandomSound(CreakSounds), P + FVector(FMath::FRandRange(-320.0f, 320.0f), FMath::FRandRange(-320.0f, 320.0f), 170.0f), 0.38f, 1400.0f, FMath::FRandRange(0.85f, 0.96f));
		}
	}
}

void ULakesideAudioSubsystem::Tick(float DeltaTime)
{
	if (!bAudioInitialized)
	{
		// Back off between failed attempts instead of grinding LoadObject every frame.
		InitRetryTimerSec -= DeltaTime;
		if (InitRetryTimerSec > 0.0f)
		{
			return;
		}
		if (TrackedDoors.Num() == 0)
		{
			RefreshAnchors();
		}
		if (AmbientLoops.Num() == 0)
		{
			// 2D forest wind bed (muffles strongly with closed doors)
			if (USoundBase* Wind = LoadSound(TEXT("S_Amb_WindForest")))
			{
				WindLoop = SpawnLoop2D(Wind, 0.42f, false, FVector::ZeroVector, 0.0f);
				if (IsValid(WindLoop))
				{
					OccludedLoops.Add(WindLoop);
				}
			}
			// Outdoor crackling fireplace loop at the hearth
			if (USoundBase* Fire = LoadSound(TEXT("S_Amb_Fireplace")))
			{
				FireplaceLoop = SpawnLoop2D(Fire, 0.62f, true, FireplaceLocation, 1150.0f);
			}
			// Shore waves along real inner lake shoreline + outer coastal surf
			struct FLakePoint { FVector Pos; const TCHAR* Asset; float Vol; float Falloff; };
			static const FLakePoint WavePoints[] = {
				{ FVector(-1456.0, 1291.0, -140.0), TEXT("S_Amb_LakeLap"), 0.55f, 4600.0f },
				{ FVector(-3234.0, 5162.0, -135.0), TEXT("S_Amb_LakeLap"), 0.50f, 4800.0f },
				{ FVector(-1019.0, 2447.0, -130.0), TEXT("S_Amb_LakeLap"), 0.50f, 4600.0f },
				{ FVector(-7085.0, -119.0, -190.0), TEXT("S_Amb_OceanSurf"), 0.58f, 5200.0f },
				{ FVector(-2651.0, -1218.0, -210.0), TEXT("S_Amb_OceanSurf"), 0.52f, 5000.0f },
				{ FVector(-22000.0, -4500.0, -150.0), TEXT("S_Amb_OceanSurf"), 0.62f, 7500.0f },
				{ FVector(-20000.0, -9000.0, -150.0), TEXT("S_Amb_OceanSurf"), 0.60f, 7500.0f },
			};
			for (const FLakePoint& P : WavePoints)
			{
				if (USoundBase* S = LoadSound(P.Asset))
				{
					if (UAudioComponent* C = SpawnLoop2D(S, P.Vol, true, P.Pos, P.Falloff))
					{
						OccludedLoops.Add(C);
					}
				}
			}
			// Creek stream by the timber boardwalk and creek valley floor
			if (USoundBase* Creek = LoadSound(TEXT("S_Amb_CreekStream")))
			{
				CreekLoop = SpawnLoop2D(Creek, 0.55f, true, FVector(-11200.0, -6320.0, 540.0), 3800.0);
				if (IsValid(CreekLoop))
				{
					OccludedLoops.Add(CreekLoop);
				}
				// Second creek point must register too — unregistered loops never muffle.
				if (UAudioComponent* C2 = SpawnLoop2D(Creek, 0.42f, true, FVector(-6700.0, -1400.0, -150.0), 3200.0))
				{
					OccludedLoops.Add(C2);
				}
			}
			// Night crickets bed (time-of-day gated in UpdateAmbientMix; starts silent)
			if (USoundBase* Cr = LoadSound(TEXT("S_Amb_Crickets")))
			{
				CricketLoop = SpawnLoop2D(Cr, 0.0f, false, FVector::ZeroVector, 0.0f);
				if (IsValid(CricketLoop))
				{
					OccludedLoops.Add(CricketLoop);
				}
			}
			for (int i = 1; i <= 4; ++i)
			{
				if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Bird_0%d"), i)))
				{
					BirdSounds.Add(S);
				}
			}
			if (USoundBase* S = LoadSound(TEXT("S_Wood_Creak_01")))
			{
				CreakSounds.Add(S);
			}
		}
		if (AmbientLoops.Num() > 0)
		{
			bAudioInitialized = true;
			UE_LOG(LogLakeside, Log, TEXT("M5 Audio: initialized %d ambient loops (occluded: %d, doors tracked: %d, exterior: %d via %s, fireplace light: %s)"), AmbientLoops.Num(), OccludedLoops.Num(), TrackedDoors.Num(), ExteriorDoors.Num(), *ExteriorDoorMatchSource, FireplaceLightComp.IsValid() ? TEXT("found") : TEXT("fallback-lit"));
		}
		else
		{
			InitAttemptCount++;
			InitRetryTimerSec = 2.0f;
			if (InitAttemptCount == 1)
			{
				UE_LOG(LogLakeside, Warning, TEXT("M5 Audio: no ambient loops started (all sound assets missing?); retrying every 2s"));
			}
		}
		return;
	}

	ScrubCooldown = FMath::Max(0.0f, ScrubCooldown - DeltaTime);
	PaintCooldown = FMath::Max(0.0f, PaintCooldown - DeltaTime);
	UpdateOcclusion(DeltaTime);
	UpdateAmbientMix(DeltaTime);
	UpdateRandomOneShots(DeltaTime);
}

int32 ULakesideAudioSubsystem::GetActiveAmbientLoopCount() const
{
	int32 N = 0;
	for (const UAudioComponent* C : AmbientLoops)
	{
		if (IsValid(C) && C->IsPlaying())
		{
			N++;
		}
	}
	return N;
}

void ULakesideAudioSubsystem::EnsureFootstepArray(TArray<TObjectPtr<USoundBase>>& Out, const TCHAR* Prefix)
{
	if (Out.Num() > 0)
	{
		return;
	}
	for (int i = 1; i <= 3; ++i)
	{
		if (USoundBase* S = LoadSound(FString(Prefix) + FString::FromInt(i)))
		{
			Out.Add(S);
		}
	}
}

void ULakesideAudioSubsystem::EnsureHammerSounds()
{
	if (HammerSounds.Num() > 0)
	{
		return;
	}
	for (int i = 1; i <= 3; ++i)
	{
		if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Tool_Hammer_0%d"), i)))
		{
			HammerSounds.Add(S);
		}
	}
}

void ULakesideAudioSubsystem::EnsurePlankSounds()
{
	if (PlankSounds.Num() > 0)
	{
		return;
	}
	for (int i = 1; i <= 3; ++i)
	{
		if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Tool_Plank_0%d"), i)))
		{
			PlankSounds.Add(S);
		}
	}
}

bool ULakesideAudioSubsystem::PlayFootstep(ELakesideFootstepSurface Surface, bool bSprint)
{
	EnsureFootstepArray(FootstepGrass, TEXT("S_Step_Grass_0"));
	EnsureFootstepArray(FootstepWood, TEXT("S_Step_Wood_0"));
	EnsureFootstepArray(FootstepStone, TEXT("S_Step_Stone_0"));
	EnsureFootstepArray(FootstepWater, TEXT("S_Step_Water_0"));
	USoundBase* S = nullptr;
	switch (Surface)
	{
	case ELakesideFootstepSurface::Wood: S = PickRandomSound(FootstepWood); break;
	case ELakesideFootstepSurface::Stone: S = PickRandomSound(FootstepStone); break;
	case ELakesideFootstepSurface::Water: S = PickRandomSound(FootstepWater); break;
	default: S = PickRandomSound(FootstepGrass); break;
	}
	if (!S)
	{
		return false;
	}
	FootstepCounter++;
	// Footsteps are close to the player's ears: keep pitch/volume gentle.
	// Wood planks carry slight resonance.
	const float Pitch = FMath::FRandRange(0.90f, 1.10f);
	const float Vol = (bSprint ? 0.44f : 0.34f) * FMath::FRandRange(0.88f, 1.05f);
	const float UseVol = (Surface == ELakesideFootstepSurface::Wood) ? Vol * 1.05f : Vol;
	return IsValid(PlayOneShot2D(S, UseVol, Pitch));
}

void ULakesideAudioSubsystem::PlayHammerHit(int32 HitNumber, bool bCompleted, FVector Location)
{
	EnsureHammerSounds();
	// Rising pitch with successive strikes gives tactile repair progression
	const float Pitch = bCompleted ? 1.12f : FMath::Clamp(0.92f + 0.07f * HitNumber, 0.9f, 1.15f);
	PlayOneShotAt(PickRandomSound(HammerSounds), Location, 0.85f, 2000.0f, Pitch);
	if (bCompleted)
	{
		// Plank completion cue must self-load: a hammer-first session (no carry/trash yet)
		// previously played silence here because only other call sites loaded the array.
		EnsurePlankSounds();
		PlayOneShotAt(PickRandomSound(PlankSounds), Location, 0.6f, 2200.0f, 1.05f);
	}
}

void ULakesideAudioSubsystem::PlayScrubTick(FVector Location)
{
	if (ScrubCooldown > 0.0f)
	{
		return;
	}
	ScrubCooldown = 0.30f;
	USoundBase* S = LoadSound(TEXT("S_Tool_Scrub_OneShot"));
	PlayOneShotAt(S, Location, 0.42f, 1300.0f, FMath::FRandRange(0.92f, 1.08f));
}

void ULakesideAudioSubsystem::PlayPaintTick(FVector Location)
{
	if (PaintCooldown > 0.0f)
	{
		return;
	}
	PaintCooldown = 0.32f;
	USoundBase* S = LoadSound(TEXT("S_Tool_Paint_OneShot"));
	PlayOneShotAt(S, Location, 0.45f, 1300.0f, FMath::FRandRange(0.90f, 1.10f));
}

void ULakesideAudioSubsystem::PlayDoorSound(bool bIsOpening, FVector Location)
{
	PlayOneShotAt(LoadSound(bIsOpening ? TEXT("S_Door_Open") : TEXT("S_Door_Close")), Location, 0.68f, 2000.0f, FMath::FRandRange(0.95f, 1.05f));
}

void ULakesideAudioSubsystem::PlayLightSwitch(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_Light_Click")), Location, 0.55f, 1200.0f, FMath::FRandRange(0.96f, 1.04f));
}

void ULakesideAudioSubsystem::PlayTrashGrab(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_Tool_PickUp")), Location, 0.55f, 1500.0f, FMath::FRandRange(0.92f, 1.06f));
}

void ULakesideAudioSubsystem::PlayTrashThrow(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_Tool_Throw")), Location, 0.6f, 1500.0f, FMath::FRandRange(0.94f, 1.08f));
}

void ULakesideAudioSubsystem::PlayTrashBinDeposit(FVector Location)
{
	EnsurePlankSounds();
	PlayOneShotAt(PickRandomSound(PlankSounds), Location, 0.62f, 1600.0f, FMath::FRandRange(0.85f, 0.98f));
}

void ULakesideAudioSubsystem::PlayCarryPickup(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_Tool_PickUp")), Location, 0.62f, 1400.0f, 0.85f);
}

void ULakesideAudioSubsystem::PlayCarryDrop(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_Tool_Throw")), Location, 0.5f, 1400.0f, 0.8f);
}

void ULakesideAudioSubsystem::PlayCarryInstall(FVector Location)
{
	EnsurePlankSounds();
	PlayOneShotAt(PickRandomSound(PlankSounds), Location, 0.8f, 2000.0f, 0.95f);
}

void ULakesideAudioSubsystem::PlayFurniturePlace(FVector Location)
{
	PlayCarryInstall(Location);
}

void ULakesideAudioSubsystem::PlayFurnitureRefund()
{
	PlayOneShot2D(LoadSound(TEXT("S_UI_Coins")), 0.35f, 1.1f);
}

void ULakesideAudioSubsystem::PlayPayoutCoins(FVector Location)
{
	PlayOneShotAt(LoadSound(TEXT("S_UI_Coins")), Location, 0.7f, 2200.0f, 1.0f);
}

void ULakesideAudioSubsystem::PlayCommissionAccept()
{
	PlayOneShot2D(LoadSound(TEXT("S_UI_Click")), 0.6f, 0.92f);
	PlayOneShot2D(LoadSound(TEXT("S_UI_Coins")), 0.28f, 1.15f);
}

void ULakesideAudioSubsystem::PlayDeviceToggle(bool bIsOpen)
{
	PlayOneShot2D(LoadSound(TEXT("S_UI_Click")), bIsOpen ? 0.45f : 0.36f, bIsOpen ? 1.05f : 0.92f);
}

FString ULakesideAudioSubsystem::RunAcousticDiagnostics()
{
	// Refresh the mix first so every reported frequency is the value actually
	// set on the components in this frame (not just the formula's target).
	UpdateOcclusion(0.5f);
	UpdateAmbientMix(0.5f);
	float OccludedMinHz = 0.0f;
	float OccludedMaxHz = 0.0f;
	for (const UAudioComponent* Comp : OccludedLoops)
	{
		const float Hz = ReadLowPassHz(Comp);
		if (Hz > 0.0f)
		{
			OccludedMinHz = (OccludedMinHz == 0.0f) ? Hz : FMath::Min(OccludedMinHz, Hz);
			OccludedMaxHz = FMath::Max(OccludedMaxHz, Hz);
		}
	}
	const FString Summary = FString::Printf(
		TEXT("AudioQA: loops=%d playing=%d initialized=%s doors=%d exterior=%d extSource=%s indoor=%d forced=%.2f doorOpen=%.2f indoorWeight=%.2f formulaHz=%.0f occludedHz=[%.0f..%.0f] windHz=%.0f cricketHz=%.0f cricketVol=%.2f fireHz=%.0f fireLit=%d oneShots=%d footsteps=%d cache=%d miss=%d"),
		AmbientLoops.Num(), GetActiveAmbientLoopCount(), bAudioInitialized ? TEXT("1") : TEXT("0"),
		TrackedDoors.Num(), ExteriorDoors.Num(), *ExteriorDoorMatchSource, bCachedIndoors ? 1 : 0, ForcedIndoorWeight, CachedDoorOpenFraction,
		CurrentIndoorWeight, CurrentAmbientCutoffHz, OccludedMinHz, OccludedMaxHz,
		ReadLowPassHz(WindLoop), ReadLowPassHz(CricketLoop), CricketVolCurrent, ReadLowPassHz(FireplaceLoop),
		IsFireplaceLit() ? 1 : 0, PlayedOneShotCount, FootstepCounter, SoundCache.Num(), SoundMissNames.Num());
	UE_LOG(LogLakeside, Log, TEXT("%s"), *Summary);
	return Summary;
}

bool ULakesideAudioSubsystem::DiagTicker(float DeltaTime)
{
	// -LakesideDiag sequence: outdoor snapshot -> forced indoor -> indoor snapshot -> clear -> outdoor snapshot.
	DiagElapsedSec += DeltaTime;
	switch (DiagStage)
	{
	case 0:
		if (DiagElapsedSec >= 4.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AudioDiag stage0 outdoor"));
			// Resolution probe (diagnostic runs only): viewport size + effective
			// screenshot at the current window size, so logs/screenshots prove how
			// many pixels the scene actually renders at before TSR output.
			if (GEngine && GEngine->GameViewport && GEngine->GameViewport->Viewport)
			{
				const FIntPoint ViewportSize = GEngine->GameViewport->Viewport->GetSizeXY();
				IConsoleVariable* SPCVar = IConsoleManager::Get().FindConsoleVariable(TEXT("r.ScreenPercentage"));
				IConsoleVariable* SGCVar = IConsoleManager::Get().FindConsoleVariable(TEXT("sg.ResolutionQuality"));
				UE_LOG(LogLakeside, Log, TEXT("M5 DiagViewport: size=%dx%d r.ScreenPercentage=%s sg.ResolutionQuality=%s"),
					ViewportSize.X, ViewportSize.Y,
					SPCVar ? *SPCVar->GetString() : TEXT("n/a"),
					SGCVar ? *SGCVar->GetString() : TEXT("n/a"));
				GEngine->Exec(GetWorld(), TEXT("Shot"));
				// Shot is a no-op in offscreen AgentMode runs; HighResShot renders
				// through the scene renderer and writes a file we can inspect.
				GEngine->Exec(GetWorld(), TEXT("HighResShot 3840x2160"));
			}
			RunAcousticDiagnostics();
			SetForcedIndoorWeight(1.0f);
			DiagStage = 1;
			DiagElapsedSec = 0.0f;
		}
		break;
	case 1:
		if (DiagElapsedSec >= 3.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AudioDiag stage1 forced-indoor"));
			RunAcousticDiagnostics();
			SetForcedIndoorWeight(-1.0f);
			DiagStage = 2;
			DiagElapsedSec = 0.0f;
		}
		break;
	case 2:
		if (DiagElapsedSec >= 3.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AudioDiag stage2 outdoor-restored"));
			RunAcousticDiagnostics();
			if (DiagTickerHandle.IsValid())
			{
				FTSTicker::GetCoreTicker().RemoveTicker(DiagTickerHandle);
				DiagTickerHandle.Reset();
			}
			return false;
		}
		break;
	default:
		break;
	}
	return true;
}

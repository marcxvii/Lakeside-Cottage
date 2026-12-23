#include "Core/LakesideAudioSubsystem.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/AudioComponent.h"
#include "Engine/World.h"
#include "Engine/HitResult.h"
#include "GameFramework/PlayerController.h"
#include "EngineUtils.h"
#include "GameFramework/Pawn.h"
#include "Interaction/LakesideDoorActor.h"
#include "Kismet/GameplayStatics.h"
#include "LakesideCottageUE.h"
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
}

void ULakesideAudioSubsystem::Deinitialize()
{
	for (UAudioComponent* Comp : AmbientLoops)
	{
		if (IsValid(Comp))
		{
			Comp->Stop();
			Comp->DestroyComponent();
		}
	}
	AmbientLoops.Reset();
	WindLoops.Reset();
	SurfLoops.Reset();
	OutdoorSpatialLoops.Reset();
	bAudioInitialized = false;
	Super::Deinitialize();
}

bool ULakesideAudioSubsystem::IsTickable() const
{
	UWorld* World = GetWorld();
	return World && (World->IsGameWorld() || World->WorldType == EWorldType::PIE);
}

USoundBase* ULakesideAudioSubsystem::LoadSound(const FString& ShortName) const
{
	return LoadObject<USoundBase>(nullptr, *(FString(AudioAssetPrefix) + ShortName + TEXT(".") + ShortName));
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

UAudioComponent* ULakesideAudioSubsystem::SpawnLoop2D(USoundBase* Sound, float Volume, bool bSpatialize, FVector Location, float FalloffCm, bool bAttachToWorld)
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
		// Spatialized exterior beds should still receive the door occlusion low-pass
		Comp->SetLowPassFilterEnabled(true);
	}
	else
	{
		Comp->SetLowPassFilterEnabled(true);
	}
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

void ULakesideAudioSubsystem::RefreshDoors()
{
	TrackedDoors.Reset();
	ExteriorDoors.Reset();
	for (TActorIterator<ALakesideDoorActor> It(GetWorld()); It; ++It)
	{
		ALakesideDoorActor* Door = *It;
		if (!IsValid(Door))
		{
			continue;
		}
		TrackedDoors.Add(Door);
		Door->OnDoorStateChanged.AddUniqueDynamic(this, &ULakesideAudioSubsystem::HandleDoorChanged);
		// Identify exterior shell doors by fixed lodge world positions so packaged builds (where
		// editor labels are unavailable) also occlude correctly.
		const FVector DoorLoc = Door->GetActorLocation();
		const bool bFront = FVector::DistSquared(DoorLoc, FVector(-410.0, -72.0, 37.0)) < FMath::Square(80.0);
		const bool bBack = FVector::DistSquared(DoorLoc, FVector(410.0, 544.0, 37.0)) < FMath::Square(80.0);
		if (bFront || bBack)
		{
			ExteriorDoors.Add(Door);
		}
	}
}

void ULakesideAudioSubsystem::HandleDoorChanged(bool bIsOpen)
{
	UE_LOG(LogLakeside, Verbose, TEXT("Door state changed (%s), occlusion will interpolate."), bIsOpen ? TEXT("open") : TEXT("closed"));
}

void ULakesideAudioSubsystem::UpdateOcclusion(float DeltaTime)
{
	if (ExteriorDoors.Num() == 0 && AmbientLoops.Num() == 0)
	{
		RefreshDoors();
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
	const float TargetIndoor = bCachedIndoors ? (1.0f - 0.45f * CachedDoorOpenFraction) : 0.0f;
	CurrentIndoorWeight = FMath::FInterpTo(CurrentIndoorWeight, TargetIndoor, DeltaTime, 3.2f);
	// Smooth door opening curve so swing sounds gradually lift the muffle
	CurrentAmbientCutoffHz = FMath::Lerp(18000.0f, 760.0f, FMath::Clamp(CurrentIndoorWeight, 0.0f, 1.0f));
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
	// Exterior 2D wind/surf beds get quiet and muffled indoors (never fully dead silent)
	const float WindVol = FMath::Lerp(0.42f, 0.08f, Indoor);
	for (UAudioComponent* Comp : WindLoops)
	{
		if (IsValid(Comp))
		{
			Comp->SetVolumeMultiplier(WindVol);
			Comp->SetLowPassFilterFrequency(FMath::Lerp(18000.0f, 680.0f, Indoor));
		}
	}

	for (UAudioComponent* Comp : SurfLoops)
	{
		if (IsValid(Comp))
		{
			Comp->SetLowPassFilterFrequency(FMath::Lerp(18000.0f, 600.0f, Indoor));
		}
	}

	for (UAudioComponent* Comp : OutdoorSpatialLoops)
	{
		if (IsValid(Comp))
		{
			// Cutoff blend on top of attenuation gives believable closed-door insulation
			const float K = 1.0f - 0.78f * Indoor;
			Comp->SetLowPassFilterFrequency(FMath::Clamp(18000.0f * K, 550.0f, 18000.0f));
		}
	}

	if (IsValid(CricketLoop))
	{
		CricketLoop->SetVolumeMultiplier(FMath::Lerp(0.32f, 0.06f, Indoor));
		CricketLoop->SetLowPassFilterFrequency(FMath::Lerp(18000.0f, 800.0f, Indoor));
	}
	if (IsValid(FireplaceLoop))
	{
		// Hearth stays warm and clear indoors, attenuated naturally outside
		FireplaceLoop->SetLowPassFilterFrequency(18000.0f);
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
		if (TrackedDoors.Num() == 0)
		{
			RefreshDoors();
		}
		if (AmbientLoops.Num() == 0)
		{
			// 2D forest wind bed (muffles strongly with closed doors)
			if (USoundBase* Wind = LoadSound(TEXT("S_Amb_WindForest")))
			{
				if (UAudioComponent* W = SpawnLoop2D(Wind, 0.42f, false, FVector::ZeroVector, 0.0f))
				{
					WindLoops.Add(W);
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
						SurfLoops.Add(C);
						OutdoorSpatialLoops.Add(C);
					}
				}
			}
			// Creek stream by the timber boardwalk and creek valley floor
			if (USoundBase* Creek = LoadSound(TEXT("S_Amb_CreekStream")))
			{
				if (UAudioComponent* C = SpawnLoop2D(Creek, 0.55f, true, FVector(-11200.0, -6320.0, 540.0), 3800.0))
				{
					CreekLoop = C;
					OutdoorSpatialLoops.Add(C);
				}
				SpawnLoop2D(Creek, 0.42f, true, FVector(-6700.0, -1400.0, -150.0), 3200.0);
			}
			// Soft night crickets bed (subtle everywhere, quieter indoors)
			if (USoundBase* Cr = LoadSound(TEXT("S_Amb_Crickets")))
			{
				CricketLoop = SpawnLoop2D(Cr, 0.32f, false, FVector::ZeroVector, 0.0f);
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
			UE_LOG(LogLakeside, Log, TEXT("M5 Audio: initialized %d ambient loops (doors tracked: %d, exterior: %d)"), AmbientLoops.Num(), TrackedDoors.Num(), ExteriorDoors.Num());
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

void ULakesideAudioSubsystem::PlayFootstep(ELakesideFootstepSurface Surface, bool bSprint)
{
	auto EnsureArr = [this](TArray<TObjectPtr<USoundBase>>& Out, const TCHAR* Prefix)
	{
		if (Out.Num() > 0) return;
		for (int i = 1; i <= 3; ++i)
		{
			if (USoundBase* S = LoadSound(FString(Prefix) + FString::FromInt(i)))
			{
				Out.Add(S);
			}
		}
	};
	EnsureArr(FootstepGrass, TEXT("S_Step_Grass_0"));
	EnsureArr(FootstepWood, TEXT("S_Step_Wood_0"));
	EnsureArr(FootstepStone, TEXT("S_Step_Stone_0"));
	EnsureArr(FootstepWater, TEXT("S_Step_Water_0"));
	USoundBase* S = nullptr;
	switch (Surface)
	{
	case ELakesideFootstepSurface::Wood: S = PickRandomSound(FootstepWood); break;
	case ELakesideFootstepSurface::Stone: S = PickRandomSound(FootstepStone); break;
	case ELakesideFootstepSurface::Water: S = PickRandomSound(FootstepWater); break;
	default: S = PickRandomSound(FootstepGrass); break;
	}
	FootstepCounter++;
	// Footsteps are close to the player's ears: keep pitch/volume gentle
	const float Pitch = FMath::FRandRange(0.90f, 1.10f);
	const float Vol = (bSprint ? 0.44f : 0.34f) * FMath::FRandRange(0.88f, 1.05f);
	if (Surface == ELakesideFootstepSurface::Wood)
	{
		// Wood planks carry slight resonance
		PlayOneShot2D(S, Vol * 1.05f, Pitch);
	}
	else
	{
		PlayOneShot2D(S, Vol, Pitch);
	}
}

void ULakesideAudioSubsystem::PlayHammerHit(int32 HitNumber, bool bCompleted, FVector Location)
{
	if (HammerSounds.Num() == 0)
	{
		for (int i = 1; i <= 3; ++i)
		{
			if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Tool_Hammer_0%d"), i)))
			{
				HammerSounds.Add(S);
			}
		}
	}
	// Rising pitch with successive strikes gives tactile repair progression
	const float Pitch = bCompleted ? 1.12f : FMath::Clamp(0.92f + 0.07f * HitNumber, 0.9f, 1.15f);
	PlayOneShotAt(PickRandomSound(HammerSounds), Location, 0.85f, 2000.0f, Pitch);
	if (bCompleted)
	{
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
	if (PlankSounds.Num() == 0)
	{
		for (int i = 1; i <= 3; ++i)
		{
			if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Tool_Plank_0%d"), i)))
			{
				PlankSounds.Add(S);
			}
		}
	}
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
	if (PlankSounds.Num() == 0)
	{
		for (int i = 1; i <= 3; ++i)
		{
			if (USoundBase* S = LoadSound(FString::Printf(TEXT("S_Tool_Plank_0%d"), i)))
			{
				PlankSounds.Add(S);
			}
		}
	}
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
	// Force refresh occlusion state snapshot and report QA summary line
	UpdateOcclusion(0.5f);
	const FString Summary = FString::Printf(
		TEXT("AudioQA: loops=%d playing=%d initialized=%s doors=%d exterior=%d indoor=%d doorOpen=%.2f indoorWeight=%.2f lowPassHz=%.0f oneShots=%d footsteps=%d"),
		AmbientLoops.Num(), GetActiveAmbientLoopCount(), bAudioInitialized ? TEXT("1") : TEXT("0"),
		TrackedDoors.Num(), ExteriorDoors.Num(), bCachedIndoors ? 1 : 0, CachedDoorOpenFraction,
		CurrentIndoorWeight, CurrentAmbientCutoffHz, PlayedOneShotCount, FootstepCounter);
	UE_LOG(LogLakeside, Log, TEXT("%s"), *Summary);
	return Summary;
}

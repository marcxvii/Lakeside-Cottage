#include "Core/LakesideAmbienceSubsystem.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Core/LakesideTimeOfDaySubsystem.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerStart.h"
#include "Math/RotationMatrix.h"
#include "EngineUtils.h"
#include "LakesideCottageUE.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialInstanceDynamic.h"

namespace
{
	FVector GetChimneyTopWorld(UWorld* World)
	{
		for (TActorIterator<AActor> It(World); It; ++It)
		{
			if (!IsValid(*It))
			{
				continue;
			}
			const FVector Loc = It->GetActorLocation();
			if (FVector::DistSquared(Loc, FVector(-185.0, -556.0, 627.0)) < FMath::Square(60.0))
			{
				return Loc + FVector(0.0, 0.0, 18.0);
			}
		}
	UE_LOG(LogLakeside, Warning, TEXT("M5 Ambience: chimney anchor not found near (-185,-556,627); smoke origin falls back to hardcoded coordinates"));
	return FVector(-185.0, -556.0, 645.0);
	}

	// Fireflies cluster along the boardwalk path, shoreline reeds and trail lamps
	TArray<FVector> BuildFireflyClusters(UWorld* World)
	{
		TArray<FVector> Anchors;
		// Trail lamps carry tag TrailLamp_Light_*
		for (TActorIterator<AActor> It(World); It; ++It)
		{
			AActor* A = *It;
			if (!IsValid(A))
			{
				continue;
			}
			bool bTrail = false;
			for (FName Tag : A->Tags)
			{
				if (Tag.ToString().StartsWith(TEXT("TrailLamp_Light_")))
				{
					bTrail = true;
					break;
				}
			}
			if (bTrail)
			{
				Anchors.Add(A->GetActorLocation());
			}
		}
		// Lakeside shore & lake meadow clusters
		Anchors.Add(FVector(-1250.0, 1800.0, 40.0));
		Anchors.Add(FVector(-1350.0, -950.0, 40.0));
		Anchors.Add(FVector(-1650.0, 900.0, 50.0));
		Anchors.Add(FVector(-900.0, 2100.0, 60.0));
		return Anchors;
	}
}

void ULakesideAmbienceSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	// Headless QA: -LakesideDiag snapshots day vs blue-hour visibility (see DiagTicker).
	if (FParse::Param(FCommandLine::Get(), TEXT("LakesideDiag")))
	{
		DiagTickerHandle = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &ULakesideAmbienceSubsystem::DiagTicker));
		UE_LOG(LogLakeside, Log, TEXT("M5 Ambience: -LakesideDiag sequence scheduled"));
	}
}

void ULakesideAmbienceSubsystem::Deinitialize()
{
	if (DiagTickerHandle.IsValid())
	{
		FTSTicker::GetCoreTicker().RemoveTicker(DiagTickerHandle);
		DiagTickerHandle.Reset();
	}
	auto Cleanup = [](TObjectPtr<UInstancedStaticMeshComponent>& Comp)
	{
		if (IsValid(Comp))
		{
			Comp->ClearInstances();
			Comp->DestroyComponent();
		}
		Comp = nullptr;
	};
	Cleanup(SmokeISM);
	Cleanup(DustISM);
	Cleanup(EmberISM);
	Cleanup(FireflyISM);
	bReady = false;
	bSeedsBuilt = false;
	bInitializedWorld = false;
	Super::Deinitialize();
}

bool ULakesideAmbienceSubsystem::IsTickable() const
{
	UWorld* World = GetWorld();
	return World && (World->IsGameWorld() || World->WorldType == EWorldType::PIE) && !IsRunningDedicatedServer();
}

void ULakesideAmbienceSubsystem::BuildSeeds()
{
	UWorld* World = GetWorld();
	if (!World || bSeedsBuilt)
	{
		return;
	}

	// 1. Chimney smoke plume: 36 soft puffs rising and drifting gently
	const FVector ChimneyTop = GetChimneyTopWorld(World);
	SmokeSeeds.Reset(36);
	for (int i = 0; i < 36; ++i)
	{
		FPuffSeed S;
		S.Origin = ChimneyTop + FVector(FMath::FRandRange(-6.0f, 6.0f), FMath::FRandRange(-6.0f, 6.0f), 0.0f);
		S.PeriodSec = FMath::FRandRange(9.0f, 13.5f);
		S.Phase = static_cast<float>(i) / 36.0f;
		S.RiseCm = FMath::FRandRange(420.0f, 560.0f);
		S.DriftCm = FMath::FRandRange(120.0f, 210.0f);
		S.BaseSize = FMath::FRandRange(38.0f, 56.0f);
		S.Color = FLinearColor(0.74f, 0.73f, 0.71f, 1.0f);
		S.MaxOpacity = 0.42f;
		S.Glow = 1.0f;
		SmokeSeeds.Add(S);
	}

	// 2. Interior sunlit dust motes: floating in living room, dining and study sunbeams
	const FVector RoomBoxes[][2] = {
		{ FVector(-360.0, -460.0, 65.0), FVector(-90.0, -240.0, 300.0) },
		{ FVector(-360.0, -220.0, 65.0), FVector(-60.0, 220.0, 300.0) },
		{ FVector(90.0, -100.0, 65.0), FVector(370.0, 200.0, 300.0) },
	};
	DustSeeds.Reset(78);
	for (int i = 0; i < 78; ++i)
	{
		const int BoxIdx = i % 3;
		const FVector MinB = RoomBoxes[BoxIdx][0];
		const FVector MaxB = RoomBoxes[BoxIdx][1];
		FPuffSeed S;
		S.Origin = FVector(
			FMath::FRandRange(MinB.X, MaxB.X),
			FMath::FRandRange(MinB.Y, MaxB.Y),
			FMath::FRandRange(MinB.Z, MaxB.Z));
		S.PeriodSec = FMath::FRandRange(7.0f, 13.0f);
		S.Phase = FMath::FRandRange(0.0f, 1.0f);
		S.RiseCm = FMath::FRandRange(10.0f, 28.0f);
		S.DriftCm = FMath::FRandRange(8.0f, 18.0f);
		S.BaseSize = FMath::FRandRange(1.1f, 2.2f);
		S.Color = FLinearColor(1.0f, 0.92f, 0.74f, 1.0f);
		S.MaxOpacity = 0.34f;
		S.Glow = 0.85f;
		DustSeeds.Add(S);
	}

	// 3. Hearth flame tongues + drifting embers rising from the ember bed at Z=56
	const FVector EmberOrigin(-185.0, -546.0, 56.0);
	EmberSeeds.Reset(28);
	for (int i = 0; i < 28; ++i)
	{
		const bool bFlame = (i < 16);
		FPuffSeed S;
		S.Origin = EmberOrigin + FVector(FMath::FRandRange(-18.0f, 18.0f), FMath::FRandRange(-20.0f, 20.0f), bFlame ? 4.0f : 18.0f);
		S.PeriodSec = bFlame ? FMath::FRandRange(1.1f, 2.0f) : FMath::FRandRange(3.2f, 5.0f);
		S.Phase = FMath::FRandRange(0.0f, 1.0f);
		S.RiseCm = bFlame ? FMath::FRandRange(26.0f, 44.0f) : FMath::FRandRange(60.0f, 95.0f);
		S.DriftCm = bFlame ? 5.0f : 10.0f;
		S.BaseSize = bFlame ? FMath::FRandRange(10.0f, 16.0f) : FMath::FRandRange(1.5f, 2.6f);
		S.Color = bFlame ? FLinearColor(1.0f, 0.44f, 0.10f, 1.0f) : FLinearColor(1.0f, 0.56f, 0.16f, 1.0f);
		// Kept deliberately modest: 16 additive tongues overlap into one blob if
		// opacity/glow/size stack up (first M5 pass read as an overexposed ball).
		S.MaxOpacity = bFlame ? 0.48f : 0.85f;
		S.Glow = bFlame ? 1.3f : 3.0f;
		EmberSeeds.Add(S);
	}

	// 4. Fireflies spread across trail lamps and lakeside meadow
	const TArray<FVector> Anchors = BuildFireflyClusters(World);
	FireflySeeds.Reset(FireflyCount);
	for (int i = 0; i < FireflyCount; ++i)
	{
		FFireflySeed F;
		const FVector& Base = Anchors.IsEmpty() ? FVector(-1500.0, 500.0, 80.0) : Anchors[i % Anchors.Num()];
		F.Anchor = Base + FVector(FMath::FRandRange(-320.0f, 320.0f), FMath::FRandRange(-320.0f, 320.0f), FMath::FRandRange(-40.0f, 90.0f));
		F.Phase = FMath::FRandRange(0.0f, UE_TWO_PI);
		F.Radius = FMath::FRandRange(25.0f, 90.0f);
		F.Speed = FMath::FRandRange(0.35f, 0.95f);
		FireflySeeds.Add(F);
	}

	// Cache fireplace point light for gentle flicker
	for (TActorIterator<AActor> It(World); It; ++It)
	{
		if (!IsValid(*It))
		{
			continue;
		}
		const FVector Loc = It->GetActorLocation();
		if (It->ActorHasTag(TEXT("CABIN_Light_Fireplace")) || FVector::DistSquared(Loc, FVector(-185.0, -520.0, 95.0)) < FMath::Square(50.0))
		{
			// Only stop searching once a real light component is bound; a matching
			// actor without one must not abort the scan (first pass broke here).
			if (UPointLightComponent* PL = It->FindComponentByClass<UPointLightComponent>())
			{
				FireplaceLightComp = PL;
				CachedFireBaseIntensity = FMath::Max(30.0f, PL->Intensity);
				break;
			}
		}
	}

	bSeedsBuilt = true;
}

UInstancedStaticMeshComponent* ULakesideAmbienceSubsystem::EnsurePuffISM()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return nullptr;
	}
	UInstancedStaticMeshComponent* ISM = NewObject<UInstancedStaticMeshComponent>(World, NAME_None, RF_Transient);
	ISM->SetMobility(EComponentMobility::Movable);
	ISM->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane")));
	ISM->SetMaterial(0, PuffMaterial);
	ISM->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ISM->SetCastShadow(false);
	ISM->bCastDynamicShadow = false;
	ISM->bAffectDynamicIndirectLighting = false;
	ISM->SetNumCustomDataFloats(2);
	// Default puff cull range; Dust/Ember/Firefly override after creation in Tick.
	ISM->InstanceStartCullDistance = 6000;
	ISM->InstanceEndCullDistance = 9000;
	ISM->RegisterComponentWithWorld(World);
	return ISM;
}

UInstancedStaticMeshComponent* ULakesideAmbienceSubsystem::EnsureFireflyISM()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return nullptr;
	}
	UInstancedStaticMeshComponent* ISM = NewObject<UInstancedStaticMeshComponent>(World, NAME_None, RF_Transient);
	ISM->SetMobility(EComponentMobility::Movable);
	ISM->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane")));
	ISM->SetMaterial(0, GlowMaterial);
	ISM->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	ISM->SetCastShadow(false);
	ISM->bCastDynamicShadow = false;
	ISM->bAffectDynamicIndirectLighting = false;
	ISM->SetNumCustomDataFloats(2);
	ISM->RegisterComponentWithWorld(World);
	return ISM;
}

float ULakesideAmbienceSubsystem::ComputeFireflyVisibility() const
{
	UWorld* World = GetWorld();
	const ULakesideTimeOfDaySubsystem* TimeSub = World ? World->GetSubsystem<ULakesideTimeOfDaySubsystem>() : nullptr;
	const ELakesideTimePreset Preset = TimeSub ? TimeSub->GetCurrentPreset() : ELakesideTimePreset::Day;
	if (Preset == ELakesideTimePreset::BlueHour)
	{
		return 1.0f;
	}
	if (Preset == ELakesideTimePreset::Dusk)
	{
		return 0.55f;
	}
	return 0.0f;
}

float ULakesideAmbienceSubsystem::ComputeDaylightFactor() const
{
	UWorld* World = GetWorld();
	const ULakesideTimeOfDaySubsystem* TimeSub = World ? World->GetSubsystem<ULakesideTimeOfDaySubsystem>() : nullptr;
	const ELakesideTimePreset Preset = TimeSub ? TimeSub->GetCurrentPreset() : ELakesideTimePreset::Day;
	if (Preset == ELakesideTimePreset::BlueHour)
	{
		return 0.40f;
	}
	if (Preset == ELakesideTimePreset::Dusk)
	{
		return 0.75f;
	}
	return 1.0f;
}

bool ULakesideAmbienceSubsystem::IsFireplaceLit() const
{
	const UPointLightComponent* Light = FireplaceLightComp.Get();
	return !Light || Light->Intensity > 5.0f;
}

void ULakesideAmbienceSubsystem::RefreshTimeOfDayAccent()
{
	// Ambient lights can also change from save presets without input; evaluated each tick via ComputeFireflyVisibility
}

void ULakesideAmbienceSubsystem::PushInstancesToISM(UInstancedStaticMeshComponent* ISM, const TArray<FTransform>& Transforms, const TArray<float>& Opacity, const TArray<float>& Glow)
{
	if (!IsValid(ISM))
	{
		return;
	}
	const int32 Current = ISM->GetNumInstances();
	const int32 Wanted = Transforms.Num();
	if (Wanted == 0)
	{
		if (Current > 0)
		{
			ISM->ClearInstances();
		}
		return;
	}

	if (Current != Wanted)
	{
		ISM->ClearInstances();
		// bWorldSpace=false: seed coordinates are world-space but this component
		// sits at the world origin with identity transform, so local == world.
		// If the component is ever attached/moved, this assumption breaks.
		TArray<FTransform> Temp = Transforms;
		ISM->AddInstances(Temp, false, false, false);
		ISM->SetNumCustomDataFloats(2);
		// Ensure custom data array matches count*2
		if (ISM->PerInstanceSMCustomData.Num() != Wanted * 2)
		{
			ISM->PerInstanceSMCustomData.SetNumZeroed(Wanted * 2);
		}
	}

	for (int32 i = 0; i < Wanted; ++i)
	{
		ISM->UpdateInstanceTransform(i, Transforms[i], false, false, false);
		ISM->SetCustomDataValue(i, 0, Opacity.IsValidIndex(i) ? Opacity[i] : 1.0f, false);
		ISM->SetCustomDataValue(i, 1, Glow.IsValidIndex(i) ? Glow[i] : 1.0f, false);
	}
	ISM->MarkRenderStateDirty();
}

void ULakesideAmbienceSubsystem::Tick(float DeltaTime)
{
	UWorld* World = GetWorld();
	if (!IsValid(World))
	{
		return;
	}

	if (!bReady)
	{
		// Back off between failed attempts; each material/MID loads at most once
		// (the first pass re-created all MIDs every frame and never retried Glow).
		InitRetryTimerSec -= DeltaTime;
		if (InitRetryTimerSec > 0.0f)
		{
			return;
		}
		if (!PuffMaterial)
		{
			PuffMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_M5_PuffSoft.M_M5_PuffSoft"));
		}
		if (!GlowMaterial)
		{
			GlowMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_M5_GlowAdd.M_M5_GlowAdd"));
		}
		if (!PuffMaterial || !GlowMaterial)
		{
			InitAttemptCount++;
			InitRetryTimerSec = 2.0f;
			if (InitAttemptCount == 1)
			{
				UE_LOG(LogLakeside, Warning, TEXT("M5 Ambience: particle materials missing (puff=%s, glow=%s); retrying every 2s"), PuffMaterial ? TEXT("ok") : TEXT("MISSING"), GlowMaterial ? TEXT("ok") : TEXT("MISSING"));
			}
			return;
		}
		if (!SmokeMID)
		{
			SmokeMID = UMaterialInstanceDynamic::Create(PuffMaterial, this);
			if (SmokeMID) SmokeMID->SetVectorParameterValue(TEXT("Tint"), SmokeTintCurrent);
		}
		if (!DustMID)
		{
			DustMID = UMaterialInstanceDynamic::Create(PuffMaterial, this);
			if (DustMID) DustMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(1.0f, 0.86f, 0.58f, 1.0f));
		}
		if (!EmberMID)
		{
			EmberMID = UMaterialInstanceDynamic::Create(GlowMaterial, this);
			if (EmberMID) EmberMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(1.0f, 0.36f, 0.08f, 1.0f));
		}
		if (!FireflyMID)
		{
			FireflyMID = UMaterialInstanceDynamic::Create(GlowMaterial, this);
			if (FireflyMID) FireflyMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(0.62f, 1.0f, 0.22f, 1.0f));
		}

		if (!SmokeISM)
		{
			SmokeISM = EnsurePuffISM();
			if (IsValid(SmokeISM)) SmokeISM->SetMaterial(0, SmokeMID);
		}
		if (!DustISM)
		{
			DustISM = EnsurePuffISM();
			if (IsValid(DustISM))
			{
				DustISM->SetMaterial(0, DustMID);
				DustISM->InstanceStartCullDistance = 1400;
				DustISM->InstanceEndCullDistance = 2200;
			}
		}
		if (!EmberISM)
		{
			EmberISM = EnsurePuffISM();
			if (IsValid(EmberISM))
			{
				EmberISM->SetMaterial(0, EmberMID);
				EmberISM->InstanceStartCullDistance = 3500;
				EmberISM->InstanceEndCullDistance = 4500;
			}
		}
		if (!FireflyISM)
		{
			FireflyISM = EnsureFireflyISM();
			if (IsValid(FireflyISM))
			{
				FireflyISM->SetMaterial(0, FireflyMID);
				FireflyISM->InstanceStartCullDistance = 5000;
				FireflyISM->InstanceEndCullDistance = 7500;
			}
		}
		BuildSeeds();
		// Ready requires materials too: a null MID would leave an ISM material-less.
		bReady = (IsValid(SmokeISM) && IsValid(DustISM) && IsValid(EmberISM) && IsValid(FireflyISM)
			&& SmokeMID && DustMID && EmberMID && FireflyMID);
		if (bReady)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 Ambience: micro-motion systems active (smoke=%d, dust=%d, embers/flames=%d, fireflies=%d)"),
				SmokeSeeds.Num(), DustSeeds.Num(), EmberSeeds.Num(), FireflyCount);
		}
		else
		{
			InitRetryTimerSec = 2.0f;
		}
		return;
	}

	ElapsedSec += DeltaTime;
	const float T = ElapsedSec;
	const float Now = World->GetTimeSeconds();

	// Camera location resolved once per tick (billboard math for ~190 instances).
	if (APlayerController* PC = World->GetFirstPlayerController())
	{
		if (PC->PlayerCameraManager)
		{
			CachedCamLoc = PC->PlayerCameraManager->GetCameraLocation();
		}
	}

	// 1. Chimney smoke (dims after sunset so unlit puffs stop glowing like light pillars)
	{
		TArray<FTransform>& Xf = ScratchTransforms;
		TArray<float>& Op = ScratchOpacity;
		TArray<float>& Gl = ScratchGlow;
		Xf.Reset();
		Op.Reset();
		Gl.Reset();
		const float Daylight = ComputeDaylightFactor();
		for (const FPuffSeed& S : SmokeSeeds)
		{
			const float Life = FMath::Fmod(S.Phase + Now / S.PeriodSec, 1.0f);
			// Smooth fade in (first 14%) and long soft fade out
			const float FadeIn = FMath::Clamp(Life / 0.14f, 0.0f, 1.0f);
			const float FadeOut = FMath::Pow(FMath::Max(0.0f, 1.0f - Life), 1.6f);
			const float Alpha = S.MaxOpacity * FadeIn * FadeOut * Daylight;
			const float Size = S.BaseSize * (0.55f + Life * 2.8f);
			const float Sway = FMath::Sin(T * 0.55f + S.Phase * 12.0f) * (15.0f + Life * 35.0f);
			const FVector Pos = S.Origin + FVector(Sway - Life * S.DriftCm * 0.6f, Life * S.DriftCm * 0.5f + FMath::Cos(T * 0.4f + S.Phase * 9.0f) * 18.0f, Life * S.RiseCm);
			const FVector Normal = (CachedCamLoc - Pos).GetSafeNormal(UE_SMALL_NUMBER, FVector(0.0f, 1.0f, 0.2f));
			Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(Size / 100.0f)));
			Op.Add(Alpha);
			Gl.Add(S.Glow);
		}
		PushInstancesToISM(SmokeISM, Xf, Op, Gl);
	}

	// 2. Interior dust motes (tiny slow drifting warm specks)
	{
		TArray<FTransform>& Xf = ScratchTransforms;
		TArray<float>& Op = ScratchOpacity;
		TArray<float>& Gl = ScratchGlow;
		Xf.Reset();
		Op.Reset();
		Gl.Reset();
		for (const FPuffSeed& S : DustSeeds)
		{
			const float Ang = T * (1.0f / S.PeriodSec) + S.Phase * UE_TWO_PI;
			const FVector Pos = S.Origin + FVector(
				FMath::Sin(Ang * 1.1f) * S.DriftCm,
				FMath::Cos(Ang * 0.9f) * S.DriftCm,
				FMath::Sin(Ang * 1.7f) * S.RiseCm);
			const float Twinkle = 0.5f + 0.5f * FMath::Sin(Ang * 4.3f);
			const FVector Normal = (CachedCamLoc - Pos).GetSafeNormal(UE_SMALL_NUMBER, FVector(0.0f, 1.0f, 0.0f));
			Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(S.BaseSize / 100.0f)));
			Op.Add(S.MaxOpacity * (0.4f + 0.6f * Twinkle));
			Gl.Add(S.Glow);
		}
		PushInstancesToISM(DustISM, Xf, Op, Gl);
	}

	// 3. Hearth flames and floating sparks (near home AND hearth lit; switch off hides flames)
	{
		bool bNearHome = true;
		if (APlayerController* PC = World->GetFirstPlayerController())
		{
			if (APawn* Pawn = PC->GetPawn())
			{
				bNearHome = (Pawn->GetActorLocation() - FVector(-185.0, -546.0, 56.0)).SizeSquared() < FMath::Square(6500.0f);
			}
		}
		TArray<FTransform>& Xf = ScratchTransforms;
		TArray<float>& Op = ScratchOpacity;
		TArray<float>& Gl = ScratchGlow;
		Xf.Reset();
		Op.Reset();
		Gl.Reset();
		if (bNearHome && IsFireplaceLit())
		{
			for (const FPuffSeed& S : EmberSeeds)
			{
				const float Life = FMath::Fmod(S.Phase + Now / S.PeriodSec, 1.0f);
				const bool bFlame = S.BaseSize > 5.0f;
				const float Alpha = bFlame
					? S.MaxOpacity * FMath::Sin(Life * PI)
					: S.MaxOpacity * FMath::Pow(FMath::Max(0.0f, 1.0f - Life), 1.5f);
				const float Size = bFlame ? S.BaseSize * (1.0f - Life * 0.55f) : S.BaseSize * (1.0f - Life * 0.5f);
				const FVector Pos = S.Origin + FVector(FMath::Sin(Life * 9.0f + S.Phase * 20.0f) * S.DriftCm, FMath::Cos(Life * 7.0f + S.Phase * 11.0f) * S.DriftCm * 0.5f, Life * S.RiseCm);
				const FVector Normal = (CachedCamLoc - Pos).GetSafeNormal(UE_SMALL_NUMBER, FVector(0.0f, 1.0f, 0.0f));
				Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(Size / 100.0f)));
				Op.Add(Alpha);
				Gl.Add(S.Glow);
			}
		}
		PushInstancesToISM(EmberISM, Xf, Op, Gl);
	}

	// 4. Fireflies (dusk & blue hour)
	{
		const float Vis = ComputeFireflyVisibility();
		TArray<FTransform>& Xf = ScratchTransforms;
		TArray<float>& Op = ScratchOpacity;
		TArray<float>& Gl = ScratchGlow;
		Xf.Reset();
		Op.Reset();
		Gl.Reset();
		if (Vis > 0.01f)
		{
			for (const FFireflySeed& F : FireflySeeds)
			{
				const float Ang = T * F.Speed + F.Phase;
				const FVector Pos = F.Anchor + FVector(FMath::Cos(Ang) * F.Radius, FMath::Sin(Ang * 0.83f) * F.Radius, FMath::Sin(Ang * 1.4f) * 28.0f);
				const float Pulse = FMath::Pow(FMath::Max(0.0f, FMath::Sin(Ang * 2.1f + F.Phase)), 4.0f);
				const FVector Normal = (CachedCamLoc - Pos).GetSafeNormal(UE_SMALL_NUMBER, FVector(0.0f, 1.0f, 0.0f));
				Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(0.085f, 0.085f, 0.085f)));
				Op.Add(Vis * (0.25f + 0.75f * Pulse));
				Gl.Add(3.0f);
			}
		}
		PushInstancesToISM(FireflyISM, Xf, Op, Gl);
	}

	// 5. Gentle fireplace light breathing (subtle, never strobing) + smoke tint by preset
	FlickerTimer -= DeltaTime;
	if (FlickerTimer <= 0.0f)
	{
		FlickerTimer = 0.12f;
		if (FireplaceLightComp.IsValid())
		{
			UPointLightComponent* PL = FireplaceLightComp.Get();
			// Respect lighting switches and time-of-day presets: off stays off, and an
			// externally-set intensity far from our cached base is adopted as the new
			// base instead of being overwritten back every 0.12s.
			if (PL->Intensity > 5.0f)
			{
				if (PL->Intensity < 0.5f * CachedFireBaseIntensity || PL->Intensity > 1.6f * CachedFireBaseIntensity)
				{
					CachedFireBaseIntensity = PL->Intensity;
				}
				else
				{
					const float Wave = 0.92f + 0.05f * FMath::Sin(T * 5.3f) + 0.03f * FMath::Sin(T * 11.7f + 1.3f);
					PL->SetIntensity(CachedFireBaseIntensity * Wave);
				}
			}
		}
		if (SmokeMID)
		{
			const float Daylight = ComputeDaylightFactor();
			const FLinearColor NightTint(0.34f, 0.35f, 0.38f, 1.0f);
			const FLinearColor DayTint(0.80f, 0.79f, 0.78f, 1.0f);
			const FLinearColor TargetTint(
				FMath::Lerp(NightTint.R, DayTint.R, Daylight),
				FMath::Lerp(NightTint.G, DayTint.G, Daylight),
				FMath::Lerp(NightTint.B, DayTint.B, Daylight),
				1.0f);
			SmokeTintCurrent = FLinearColor(
				FMath::Lerp(SmokeTintCurrent.R, TargetTint.R, 0.25f),
				FMath::Lerp(SmokeTintCurrent.G, TargetTint.G, 0.25f),
				FMath::Lerp(SmokeTintCurrent.B, TargetTint.B, 0.25f),
				1.0f);
			SmokeMID->SetVectorParameterValue(TEXT("Tint"), SmokeTintCurrent);
		}
	}
}

bool ULakesideAmbienceSubsystem::DiagTicker(float DeltaTime)
{
	// -LakesideDiag sequence: day snapshot -> blue hour snapshot -> restore day.
	DiagElapsedSec += DeltaTime;
	switch (DiagStage)
	{
	case 0:
		if (DiagElapsedSec >= 4.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AmbienceDiag stage0 day"));
			RunAmbienceDiagnostics();
			if (UWorld* World = GetWorld())
			{
				if (ULakesideTimeOfDaySubsystem* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>())
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::BlueHour);
				}
			}
			DiagStage = 1;
			DiagElapsedSec = 0.0f;
		}
		break;
	case 1:
		if (DiagElapsedSec >= 3.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AmbienceDiag stage1 bluehour"));
			RunAmbienceDiagnostics();
			if (UWorld* World = GetWorld())
			{
				if (ULakesideTimeOfDaySubsystem* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>())
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
				}
			}
			DiagStage = 2;
			DiagElapsedSec = 0.0f;
		}
		break;
	case 2:
		if (DiagElapsedSec >= 3.0f)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 AmbienceDiag stage2 day-restored"));
			RunAmbienceDiagnostics();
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

int32 ULakesideAmbienceSubsystem::GetActivePuffCount() const
{
	int32 N = 0;
	if (IsValid(SmokeISM)) N += SmokeISM->GetNumInstances();
	if (IsValid(DustISM)) N += DustISM->GetNumInstances();
	if (IsValid(EmberISM)) N += EmberISM->GetNumInstances();
	return N;
}

FString ULakesideAmbienceSubsystem::RunAmbienceDiagnostics()
{
	const FString S = FString::Printf(
		TEXT("AmbienceQA: ready=%d activePuffs=%d smoke=%d dust=%d embers=%d fireflies=%d(timeVis=%.2f) fireLit=%d daylight=%.2f"),
		bReady ? 1 : 0, GetActivePuffCount(),
		IsValid(SmokeISM) ? SmokeISM->GetNumInstances() : 0,
		IsValid(DustISM) ? DustISM->GetNumInstances() : 0,
		IsValid(EmberISM) ? EmberISM->GetNumInstances() : 0,
		IsValid(FireflyISM) ? FireflyISM->GetNumInstances() : 0, ComputeFireflyVisibility(), IsFireplaceLit() ? 1 : 0, ComputeDaylightFactor());
	UE_LOG(LogLakeside, Log, TEXT("%s"), *S);
	return S;
}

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

void ULakesideAmbienceSubsystem::Deinitialize()
{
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
		S.BaseSize = bFlame ? FMath::FRandRange(15.0f, 23.0f) : FMath::FRandRange(1.5f, 2.6f);
		S.Color = bFlame ? FLinearColor(1.0f, 0.44f, 0.10f, 1.0f) : FLinearColor(1.0f, 0.56f, 0.16f, 1.0f);
		S.MaxOpacity = bFlame ? 0.72f : 0.95f;
		S.Glow = bFlame ? 2.6f : 5.5f;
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
			UPointLightComponent* PL = It->FindComponentByClass<UPointLightComponent>();
			if (PL)
			{
				FireplaceLightComp = PL;
				CachedFireBaseIntensity = FMath::Max(30.0f, PL->Intensity);
			}
			break;
		}
	}

	bSeedsBuilt = true;
}

static void ConfigurePuffISM(UInstancedStaticMeshComponent* ISM, UMaterialInterface* Mat, float CullCm)
{
	ISM->SetMaterial(0, Mat);
	ISM->InstanceStartCullDistance = FMath::Max(1000.0f, CullCm * 0.85f);
	ISM->InstanceEndCullDistance = CullCm;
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
	ISM->InstanceStartCullDistance = 14000;
	ISM->InstanceEndCullDistance = 17000;
	ISM->NumCustomDataFloats = 2;
	ISM->SetNumCustomDataFloats(2);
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
		if (!PuffMaterial)
		{
			PuffMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_M5_PuffSoft.M_M5_PuffSoft"));
			GlowMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_M5_GlowAdd.M_M5_GlowAdd"));
		}
		if (!PuffMaterial || !GlowMaterial)
		{
			return;
		}
		SmokeMID = UMaterialInstanceDynamic::Create(PuffMaterial, this);
		if (SmokeMID) SmokeMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(0.80f, 0.79f, 0.78f, 1.0f));
		DustMID = UMaterialInstanceDynamic::Create(PuffMaterial, this);
		if (DustMID) DustMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(1.0f, 0.86f, 0.58f, 1.0f));
		EmberMID = UMaterialInstanceDynamic::Create(GlowMaterial, this);
		if (EmberMID) EmberMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(1.0f, 0.36f, 0.08f, 1.0f));
		FireflyMID = UMaterialInstanceDynamic::Create(GlowMaterial, this);
		if (FireflyMID) FireflyMID->SetVectorParameterValue(TEXT("Tint"), FLinearColor(0.62f, 1.0f, 0.22f, 1.0f));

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
		bReady = (IsValid(SmokeISM) && IsValid(DustISM) && IsValid(EmberISM) && IsValid(FireflyISM));
		if (bReady)
		{
			UE_LOG(LogLakeside, Log, TEXT("M5 Ambience: micro-motion systems active (smoke=%d, dust=%d, embers/flames=%d, fireflies=%d)"),
				SmokeSeeds.Num(), DustSeeds.Num(), EmberSeeds.Num(), FireflyCount);
		}
		return;
	}

	ElapsedSec += DeltaTime;
	const float T = ElapsedSec;
	const float Now = World->GetTimeSeconds();

	// 1. Chimney smoke
	{
		TArray<FTransform> Xf;
		TArray<float> Op;
		TArray<float> Gl;
		Xf.Reserve(SmokeSeeds.Num());
		Op.Reserve(SmokeSeeds.Num());
		Gl.Reserve(SmokeSeeds.Num());
		for (const FPuffSeed& S : SmokeSeeds)
		{
			const float Life = FMath::Fmod(S.Phase + Now / S.PeriodSec, 1.0f);
			// Smooth fade in (first 14%) and long soft fade out
			const float FadeIn = FMath::Clamp(Life / 0.14f, 0.0f, 1.0f);
			const float FadeOut = FMath::Pow(FMath::Max(0.0f, 1.0f - Life), 1.6f);
			const float Alpha = S.MaxOpacity * FadeIn * FadeOut;
			const float Size = S.BaseSize * (0.55f + Life * 2.8f);
			const float Sway = FMath::Sin(T * 0.55f + S.Phase * 12.0f) * (15.0f + Life * 35.0f);
			FVector Pos = S.Origin + FVector(Sway - Life * S.DriftCm * 0.6f, Life * S.DriftCm * 0.5f + FMath::Cos(T * 0.4f + S.Phase * 9.0f) * 18.0f, Life * S.RiseCm);
			Xf.Add(FTransform(FQuat::Identity, Pos, FVector(Size / 100.0f)));
			Op.Add(Alpha);
			Gl.Add(S.Glow);
		}
		// Simpler: align plane's local Z (normal) to camera direction using LookAt style
		for (int32 i = 0; i < Xf.Num(); ++i)
		{
			const FVector Pos = Xf[i].GetLocation();
			FVector Normal = FVector(0.0f, 1.0f, 0.2f);
			if (APlayerController* PC = World->GetFirstPlayerController())
			{
				if (PC->PlayerCameraManager)
				{
					Normal = (PC->PlayerCameraManager->GetCameraLocation() - Pos).GetSafeNormal();
				}
			}
			const FQuat Q = FRotationMatrix::MakeFromZ(Normal).ToQuat();
			Xf[i] = FTransform(Q, Pos, Xf[i].GetScale3D());
		}
		PushInstancesToISM(SmokeISM, Xf, Op, Gl);
	}

	// 2. Interior dust motes (tiny slow drifting warm specks)
	{
		TArray<FTransform> Xf;
		TArray<float> Op;
		TArray<float> Gl;
		for (const FPuffSeed& S : DustSeeds)
		{
			const float Ang = T * (1.0f / S.PeriodSec) + S.Phase * UE_TWO_PI;
			FVector Pos = S.Origin + FVector(
				FMath::Sin(Ang * 1.1f) * S.DriftCm,
				FMath::Cos(Ang * 0.9f) * S.DriftCm,
				FMath::Sin(Ang * 1.7f) * S.RiseCm);
			const float Twinkle = 0.5f + 0.5f * FMath::Sin(Ang * 4.3f);
			FVector Normal = FVector(0.0f, 1.0f, 0.0f);
			if (APlayerController* PC = World->GetFirstPlayerController())
			{
				if (PC->PlayerCameraManager)
				{
					Normal = (PC->PlayerCameraManager->GetCameraLocation() - Pos).GetSafeNormal();
				}
			}
			Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(S.BaseSize / 100.0f)));
			Op.Add(S.MaxOpacity * (0.4f + 0.6f * Twinkle));
			Gl.Add(S.Glow);
		}
		PushInstancesToISM(DustISM, Xf, Op, Gl);
	}

	// 3. Hearth flames and floating sparks (only render when player reasonably near home or interior)
	{
		bool bNearHome = true;
		if (APlayerController* PC = World->GetFirstPlayerController())
		{
			if (APawn* Pawn = PC->GetPawn())
			{
				bNearHome = (Pawn->GetActorLocation() - FVector(-185.0, -546.0, 56.0)).SizeSquared() < FMath::Square(6500.0f);
			}
		}
		TArray<FTransform> Xf;
		TArray<float> Op;
		TArray<float> Gl;
		if (bNearHome)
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
				FVector Normal = FVector(0.0f, 1.0f, 0.0f);
				if (APlayerController* PC = World->GetFirstPlayerController())
				{
					if (PC->PlayerCameraManager)
					{
						Normal = (PC->PlayerCameraManager->GetCameraLocation() - Pos).GetSafeNormal();
					}
				}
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
		TArray<FTransform> Xf;
		TArray<float> Op;
		TArray<float> Gl;
		if (Vis > 0.01f)
		{
			for (const FFireflySeed& F : FireflySeeds)
			{
				const float Ang = T * F.Speed + F.Phase;
				FVector Pos = F.Anchor + FVector(FMath::Cos(Ang) * F.Radius, FMath::Sin(Ang * 0.83f) * F.Radius, FMath::Sin(Ang * 1.4f) * 28.0f);
				const float Pulse = FMath::Pow(FMath::Max(0.0f, FMath::Sin(Ang * 2.1f + F.Phase)), 4.0f);
				FVector Normal = FVector(0.0f, 1.0f, 0.0f);
				if (APlayerController* PC = World->GetFirstPlayerController())
				{
					if (PC->PlayerCameraManager)
					{
						Normal = (PC->PlayerCameraManager->GetCameraLocation() - Pos).GetSafeNormal();
					}
				}
				Xf.Add(FTransform(FRotationMatrix::MakeFromZ(Normal).ToQuat(), Pos, FVector(0.085f, 0.085f, 0.085f)));
				Op.Add(Vis * (0.25f + 0.75f * Pulse));
				Gl.Add(5.5f);
			}
		}
		PushInstancesToISM(FireflyISM, Xf, Op, Gl);
	}

	// 5. Gentle fireplace light breathing (subtle, never strobing)
	FlickerTimer -= DeltaTime;
	if (FlickerTimer <= 0.0f && FireplaceLightComp.IsValid())
	{
		FlickerTimer = 0.12f;
		UPointLightComponent* PL = FireplaceLightComp.Get();
		// Respect lighting switches: if switch turns it off (intensity 0), keep quiet
		if (PL->Intensity > 5.0f)
		{
			const float Wave = 0.92f + 0.05f * FMath::Sin(T * 5.3f) + 0.03f * FMath::Sin(T * 11.7f + 1.3f);
			const float Base = FMath::Max(30.0f, CachedFireBaseIntensity);
			PL->SetIntensity(Base * Wave);
		}
	}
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
		TEXT("AmbienceQA: ready=%d activePuffs=%d smoke=%d dust=%d embers=%d fireflies=%d(timeVis=%.2f)"),
		bReady ? 1 : 0, GetActivePuffCount(),
		IsValid(SmokeISM) ? SmokeISM->GetNumInstances() : 0,
		IsValid(DustISM) ? DustISM->GetNumInstances() : 0,
		IsValid(EmberISM) ? EmberISM->GetNumInstances() : 0,
		IsValid(FireflyISM) ? FireflyISM->GetNumInstances() : 0, ComputeFireflyVisibility());
	UE_LOG(LogLakeside, Log, TEXT("%s"), *S);
	return S;
}

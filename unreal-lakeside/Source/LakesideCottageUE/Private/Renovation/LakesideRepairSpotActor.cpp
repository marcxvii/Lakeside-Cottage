#include "Renovation/LakesideRepairSpotActor.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideRenovationSubsystem.h"

namespace
{
	UStaticMeshComponent* MakeNailPart(AActor* Owner, USceneComponent* Parent, const TCHAR* Name)
	{
		UStaticMeshComponent* Comp = Owner->CreateDefaultSubobject<UStaticMeshComponent>(Name);
		Comp->SetupAttachment(Parent);
		Comp->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Comp->SetCastShadow(false);
		return Comp;
	}
}

ALakesideRepairSpotActor::ALakesideRepairSpotActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = false;

	SceneRoot = CreateDefaultSubobject<USceneComponent>(TEXT("SceneRoot"));
	SetRootComponent(SceneRoot);

	VisualPivot = CreateDefaultSubobject<USceneComponent>(TEXT("VisualPivot"));
	VisualPivot->SetupAttachment(SceneRoot);

	// Reuses existing serialized component slots so Lakeside_Main.umap loads with zero warnings.
	// BrokenPlankA is the single crafted loose wooden board seated flush at its hinged end;
	// BrokenPlankB stays hidden; CrackAccent serves as the thin recessed shadow seam underneath.
	BrokenPlankA = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BrokenPlankA"));
	BrokenPlankA->SetupAttachment(VisualPivot);
	BrokenPlankA->SetCollisionProfileName(TEXT("BlockAll"));

	BrokenPlankB = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BrokenPlankB"));
	BrokenPlankB->SetupAttachment(VisualPivot);
	BrokenPlankB->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	BrokenPlankB->SetVisibility(false);

	CrackAccent = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("CrackAccent"));
	CrackAccent->SetupAttachment(VisualPivot);
	CrackAccent->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	CrackAccent->SetCastShadow(false);

	NailShaft0 = MakeNailPart(this, VisualPivot, TEXT("NailShaft0"));
	NailShaft1 = MakeNailPart(this, VisualPivot, TEXT("NailShaft1"));
	NailShaft2 = MakeNailPart(this, VisualPivot, TEXT("NailShaft2"));
	NailHead0 = MakeNailPart(this, VisualPivot, TEXT("NailHead0"));
	NailHead1 = MakeNailPart(this, VisualPivot, TEXT("NailHead1"));
	NailHead2 = MakeNailPart(this, VisualPivot, TEXT("NailHead2"));

	SpotLabel = FText::FromString(TEXT("翘起木板"));
	PlankSize = FVector(0.74f, 0.22f, 0.026f);
}

void ALakesideRepairSpotActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	UStaticMesh* Cyl = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	UMaterialInterface* DeckMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_Deck.M_Lodge_Deck"));
	if (!DeckMat)
	{
		DeckMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_WoodExt.M_Lodge_WoodExt"));
	}
	UMaterialInterface* SteelMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_SteelBrushed.M_Lodge_SteelBrushed"));
	if (!SteelMat)
	{
		SteelMat = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Materials/M_Lodge_SteelBlack.M_Lodge_SteelBlack"));
	}
	UMaterialInterface* SolidMat = ULakesideRenovationSubsystem::LoadSolidMaterial();

	if (Cube)
	{
		if (!BrokenPlankA->GetStaticMesh())
		{
			BrokenPlankA->SetStaticMesh(Cube);
		}
		if (!CrackAccent->GetStaticMesh())
		{
			CrackAccent->SetStaticMesh(Cube);
		}
	}

	bUsingTexturedWood = (DeckMat != nullptr);
	if (DeckMat)
	{
		BrokenPlankA->SetMaterial(0, DeckMat);
		PlankMID = nullptr;
	}
	else if (SolidMat)
	{
		PlankMID = UMaterialInstanceDynamic::Create(SolidMat, this);
		if (PlankMID)
		{
			PlankMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.24f, 0.14f, 0.07f, 1.0f));
			PlankMID->SetScalarParameterValue(TEXT("Roughness"), 0.80f);
			BrokenPlankA->SetMaterial(0, PlankMID);
		}
	}

	if (BrokenPlankB)
	{
		BrokenPlankB->SetVisibility(false);
		BrokenPlankB->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}

	if (SolidMat)
	{
		if (UMaterialInstanceDynamic* ShadowMID = UMaterialInstanceDynamic::Create(SolidMat, this))
		{
			ShadowMID->SetVectorParameterValue(TEXT("Color"), FLinearColor(0.025f, 0.018f, 0.012f, 1.0f));
			ShadowMID->SetScalarParameterValue(TEXT("Roughness"), 0.98f);
			CrackAccent->SetMaterial(0, ShadowMID);
		}
	}

	UStaticMeshComponent* Shafts[3] = { NailShaft0, NailShaft1, NailShaft2 };
	UStaticMeshComponent* Heads[3] = { NailHead0, NailHead1, NailHead2 };
	UMaterialInterface* NailMat = SteelMat ? SteelMat : SolidMat;
	for (int32 i = 0; i < 3; ++i)
	{
		if (Cyl && Shafts[i])
		{
			Shafts[i]->SetStaticMesh(Cyl);
		}
		if (Cyl && Heads[i])
		{
			Heads[i]->SetStaticMesh(Cyl);
		}
		if (NailMat)
		{
			if (Shafts[i])
			{
				Shafts[i]->SetMaterial(0, NailMat);
			}
			if (Heads[i])
			{
				Heads[i]->SetMaterial(0, NailMat);
			}
		}
	}

	CurrentDamageRatio = bIsRepaired ? 0.0f : 1.0f - (static_cast<float>(HitsDone) / FMath::Max(1.0f, static_cast<float>(MaxHits)));
	ApplyDamagePose(CurrentDamageRatio);
	ApplyRepairedVisibility(bIsRepaired);
}

void ALakesideRepairSpotActor::BeginPlay()
{
	Super::BeginPlay();
	OnConstruction(GetActorTransform());

	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->RegisterRepairSpot(this);
		}
	}
}

void ALakesideRepairSpotActor::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->UnregisterRepairSpot(this);
		}
	}
	Super::EndPlay(EndPlayReason);
}

void ALakesideRepairSpotActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (!bBouncing && !bSinking && !bSettlingFinal)
	{
		SetActorTickEnabled(false);
		return;
	}

	float NailDip = 0.0f;
	if (bBouncing)
	{
		BounceTimer += DeltaTime;
		const float BounceT = FMath::Clamp(BounceTimer / 0.16f, 0.0f, 1.0f);
		NailDip = FMath::Sin(BounceT * PI) * 0.18f;
		if (BounceT >= 1.0f)
		{
			bBouncing = false;
		}
	}

	bool bSinkFinished = false;
	if (bSinking)
	{
		SinkElapsed += DeltaTime;
		const float T = FMath::Clamp(SinkElapsed / FMath::Max(0.01f, SinkDuration), 0.0f, 1.0f);
		const float EaseOut = 1.0f - FMath::Pow(1.0f - T, 2.0f);
		CurrentDamageRatio = FMath::Lerp(SinkFrom, SinkTo, EaseOut);
		bSinkFinished = (T >= 1.0f);
	}

	// ApplyDamagePose moves and rotates BrokenPlankA with the pose, so its
	// collision follows the component transform. The nail dip below only
	// offsets the separate non-colliding nails. Hiding and collision
	// shutdown happen once, in FinalizeSettledRepair or instant restore.
	ApplyDamagePose(CurrentDamageRatio);
	if (bBouncing || NailDip > 0.0f)
	{
		UStaticMeshComponent* Nails[] = { NailShaft0, NailShaft1, NailShaft2, NailHead0, NailHead1, NailHead2 };
		for (UStaticMeshComponent* Nail : Nails)
		{
			if (Nail) Nail->AddRelativeLocation(FVector(0, 0, -NailDip));
		}
	}

	if (bSinkFinished)
	{
		CurrentDamageRatio = SinkTo;
		ApplyDamagePose(CurrentDamageRatio);
		if (bSettlingFinal)
		{
			FinalizeSettledRepair();
			return;
		}
		bSinking = false;
	}

	if (!bBouncing && !bSinking && !bSettlingFinal)
	{
		if (VisualPivot)
		{
			VisualPivot->SetRelativeScale3D(FVector::OneVector);
		}
		SetActorTickEnabled(false);
	}
}

FText ALakesideRepairSpotActor::GetInteractPrompt_Implementation(ALakesideCharacter* Interactor) const
{
	if (bIsRepaired)
	{
		return FText::GetEmpty();
	}
	if (IsValid(Interactor) && Interactor->GetCurrentTool() == ELakesideTool::Hammer)
	{
		const int32 Left = FMath::Max(1, MaxHits - HitsDone);
		return FText::Format(FText::FromString(TEXT("点击左键钉牢木板\n还差 {0} 下")), FText::AsNumber(Left));
	}
	return FText::Format(FText::FromString(TEXT("E 换锤子修补{0}")), SpotLabel);
}

bool ALakesideRepairSpotActor::CanInteract_Implementation(ALakesideCharacter* Interactor) const
{
	return !bIsRepaired && IsValid(Interactor);
}

void ALakesideRepairSpotActor::Interact_Implementation(ALakesideCharacter* Interactor)
{
	if (IsValid(Interactor) && Interactor->GetCurrentTool() != ELakesideTool::Hammer)
	{
		Interactor->SetCurrentTool(ELakesideTool::Hammer);
	}
}

bool ALakesideRepairSpotActor::Strike(ALakesideCharacter* Interactor)
{
	return StrikeAtWorldPoint(Interactor, GetActorLocation() + FVector(0.0f, 0.0f, 5.0f), FVector::UpVector);
}

bool ALakesideRepairSpotActor::StrikeAtWorldPoint(ALakesideCharacter* Interactor, const FVector& WorldHitPoint, const FVector& WorldHitNormal)
{
	if (bIsRepaired)
	{
		return false;
	}

	HitsDone = FMath::Clamp(HitsDone + 1, 0, MaxHits);
	const bool bFinalHit = (HitsDone >= MaxHits);
	const float TargetDamage = 1.0f - (static_cast<float>(HitsDone) / FMath::Max(1.0f, static_cast<float>(MaxHits)));

	PendingHitPoint = WorldHitPoint.ContainsNaN() ? GetActorLocation() + FVector(0.0f, 0.0f, 5.0f) : WorldHitPoint;
	PendingHitNormal = (WorldHitNormal.IsNearlyZero() || WorldHitNormal.ContainsNaN()) ? FVector::UpVector : WorldHitNormal.GetSafeNormal();
	bHasPendingHit = true;

	// Smooth ease-out sink from the pose on screen right now. A rapid follow-up
	// strike re-targets from CurrentDamageRatio, so poses never jump or drift.
	SinkFrom = CurrentDamageRatio;
	SinkTo = TargetDamage;
	SinkElapsed = 0.0f;
	SinkDuration = bFinalHit ? 0.24f : 0.20f;
	bSinking = true;
	bSettlingFinal = bFinalHit;

	// Commit completion immediately so counts, prompts and saves during the
	// settle window already see this spot as repaired. Hiding, collision
	// shutdown, completion sound and the large chip burst wait for landing.
	if (bFinalHit)
	{
		bIsRepaired = true;
	}

	bBouncing = true;
	BounceTimer = 0.0f;
	SetActorTickEnabled(true);

	if (IsValid(Interactor))
	{
		// Tactile single-impulse camera kick (gentle, well within comfort budget)
		Interactor->TriggerCameraKick(-0.75f - 0.15f * HitsDone, 0.12f);
	}

	const FVector ChipOrigin = PendingHitPoint + PendingHitNormal * 2.0f;
	const int32 ChipCount = bFinalHit ? 10 : FMath::Clamp(4 + HitsDone * 2, 6, 8);
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->SpawnBurstParticles(ChipOrigin, PendingHitNormal, FLinearColor(0.58f, 0.40f, 0.22f, 1.0f), ChipCount, 175.0f, 2.5f);
			if (bFinalHit)
			{
				Sub->RefreshAndBroadcastStats();
				Sub->PersistCompletedTargets();
			}
		}
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			// Per-blow tap now; the completion cue fires when the board lands.
			Audio->PlayHammerHit(HitsDone, false, PendingHitPoint);
		}
	}

	return bFinalHit;
}

void ALakesideRepairSpotActor::FinalizeSettledRepair()
{
	bSettlingFinal = false;
	bSinking = false;
	bBouncing = false;
	CurrentDamageRatio = 0.0f;
	ApplyDamagePose(0.0f);
	ApplyRepairedVisibility(true);

	const FVector BurstOrigin = bHasPendingHit ? PendingHitPoint + PendingHitNormal * 2.0f : GetActorLocation() + FVector(0.0f, 0.0f, 5.0f);
	const FVector BurstNormal = bHasPendingHit ? PendingHitNormal : FVector::UpVector;
	bHasPendingHit = false;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->SpawnBurstParticles(BurstOrigin, BurstNormal, FLinearColor(0.58f, 0.40f, 0.22f, 1.0f), 13, 190.0f, 2.6f);
		}
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayHammerHit(HitsDone, true, BurstOrigin);
		}
	}
	NotifyRepairCompletedOnce();
	SetActorTickEnabled(false);
}

void ALakesideRepairSpotActor::NotifyRepairCompletedOnce()
{
	if (!bIsRepaired || bCompletionNotified)
	{
		return;
	}
	bCompletionNotified = true;
	if (UWorld* World = GetWorld())
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->NotifyRepairCompleted(this);
		}
	}
}

void ALakesideRepairSpotActor::SetRepairedInstant(bool bSilent)
{
	if (bIsRepaired && !bSinking && !bSettlingFinal && bFinalizedHidden)
	{
		return;
	}
	// Instant restore cancels every pending sink/settle with no residue.
	bIsRepaired = true;
	HitsDone = MaxHits;
	bSinking = false;
	bSettlingFinal = false;
	bBouncing = false;
	bHasPendingHit = false;
	CurrentDamageRatio = 0.0f;
	SetActorTickEnabled(false);
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
	}
	ApplyDamagePose(0.0f);
	ApplyRepairedVisibility(true);

	if (!bSilent)
	{
		NotifyRepairCompletedOnce();
	}
	else
	{
		bCompletionNotified = true;
	}
}

void ALakesideRepairSpotActor::ResetRepairState()
{
	bIsRepaired = false;
	HitsDone = 0;
	bCompletionNotified = false;
	bSinking = false;
	bSettlingFinal = false;
	bBouncing = false;
	bHasPendingHit = false;
	SinkElapsed = 0.0f;
	CurrentDamageRatio = 1.0f;
	SetActorTickEnabled(false);
	if (VisualPivot)
	{
		VisualPivot->SetRelativeScale3D(FVector::OneVector);
	}
	ApplyDamagePose(1.0f);
	ApplyRepairedVisibility(false);
}

void ALakesideRepairSpotActor::ApplyRepairedVisibility(bool bRepairedState)
{
	bFinalizedHidden = bRepairedState;
	// Once nailed down, hide the entire loose-board overlay and clear collision
	// so the underlying floor or structure returns completely clean to its original look.
	if (VisualPivot)
	{
		VisualPivot->SetVisibility(!bRepairedState, true);
	}
	if (BrokenPlankB)
	{
		BrokenPlankB->SetVisibility(false);
		BrokenPlankB->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	}
	if (BrokenPlankA)
	{
		BrokenPlankA->SetCollisionEnabled(bRepairedState ? ECollisionEnabled::NoCollision : ECollisionEnabled::QueryAndPhysics);
		if (!bRepairedState)
		{
			BrokenPlankA->SetCollisionProfileName(TEXT("BlockAll"));
		}
	}
}

void ALakesideRepairSpotActor::ApplyDamagePose(float DamageRatio)
{
	const float D = FMath::Clamp(DamageRatio, 0.0f, 1.0f);
	// Plank dimensions in centimeters (BasicShapes/Cube is 100cm across).
	const float Len = FMath::Clamp(PlankSize.X * 100.0f, 48.0f, 92.0f);
	const float Wid = FMath::Clamp(PlankSize.Y * 100.0f, 16.0f, 30.0f);
	const float Thick = FMath::Clamp(PlankSize.Z * 100.0f, 2.2f, 3.6f);

	// Hinged flush at X = -Len/2, Z = 0 so the plank NEVER floats or clips below the deck.
	const float LiftDeg = D * 5.8f;
	const float Rad = FMath::DegreesToRadians(LiftDeg);
	const float CosA = FMath::Cos(Rad);
	const float SinA = FMath::Sin(Rad);
	const float HalfL = Len * 0.5f;
	const float HalfH = Thick * 0.5f;
	const float CenterX = -HalfL + HalfL * CosA - HalfH * SinA;
	const float CenterZ = HalfL * SinA + HalfH * CosA;

	// BrokenPlankA carries collision and follows this pose transform; the
	// nails below are separate non-colliding parts positioned from the same pose.
	if (BrokenPlankA)
	{
		BrokenPlankA->SetRelativeScale3D(FVector(Len / 100.0f, Wid / 100.0f, Thick / 100.0f));
		BrokenPlankA->SetRelativeLocation(FVector(CenterX, 0.0f, CenterZ));
		BrokenPlankA->SetRelativeRotation(FRotator(LiftDeg, 0.0f, 0.0f));
	}

	// Thin dark shadow seam right underneath the lifted half of the board.
	if (CrackAccent)
	{
		CrackAccent->SetVisibility(D > 0.05f && !bFinalizedHidden);
		CrackAccent->SetRelativeScale3D(FVector((Len * 0.68f) / 100.0f, (Wid * 0.90f) / 100.0f, 0.002f));
		CrackAccent->SetRelativeLocation(FVector(Len * 0.14f, 0.0f, 0.18f));
		CrackAccent->SetRelativeRotation(FRotator::ZeroRotator);
	}

	// Three popped steel nails along the raised end; each hammer hit drives them deeper.
	UStaticMeshComponent* Shafts[3] = { NailShaft0, NailShaft1, NailShaft2 };
	UStaticMeshComponent* Heads[3] = { NailHead0, NailHead1, NailHead2 };
	const float NailYs[3] = { -Wid * 0.28f, 0.0f, Wid * 0.28f };
	const float NailXs[3] = { Len * 0.34f, Len * 0.38f, Len * 0.34f };
	const float NailTilt[3] = { -5.0f, 2.0f, 6.0f };
	const float Protrude = 0.25f + D * 3.1f;

	for (int32 i = 0; i < 3; ++i)
	{
		const float LocalX = NailXs[i] + HalfL;
		const float BoardTopX = -HalfL + LocalX * CosA - Thick * SinA;
		const float BoardTopZ = LocalX * SinA + Thick * CosA;
		const float Tilt = NailTilt[i] * D;

		if (Shafts[i])
		{
			Shafts[i]->SetRelativeScale3D(FVector(0.008f, 0.008f, Protrude / 100.0f));
			Shafts[i]->SetRelativeLocation(FVector(BoardTopX, NailYs[i], BoardTopZ + Protrude * 0.5f));
			Shafts[i]->SetRelativeRotation(FRotator(Tilt, 0.0f, 0.0f));
		}
		if (Heads[i])
		{
			Heads[i]->SetRelativeScale3D(FVector(0.024f, 0.024f, 0.005f));
			Heads[i]->SetRelativeLocation(FVector(BoardTopX + FMath::Sin(FMath::DegreesToRadians(Tilt)) * Protrude * 0.45f, NailYs[i], BoardTopZ + Protrude));
			Heads[i]->SetRelativeRotation(FRotator(Tilt, 0.0f, 0.0f));
		}
	}

	if (!bUsingTexturedWood && PlankMID)
	{
		const FLinearColor Worn(0.14f, 0.08f, 0.04f, 1.0f);
		const FLinearColor Fresh(0.28f, 0.16f, 0.08f, 1.0f);
		PlankMID->SetVectorParameterValue(TEXT("Color"), FMath::Lerp(Fresh, Worn, D));
	}
}

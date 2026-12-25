#include "Renovation/LakesidePlacementComponent.h"
#include "Camera/CameraComponent.h"
#include "CollisionQueryParams.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/OverlapResult.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "LakesideCottageUE.h"
#include "Materials/MaterialInterface.h"
#include "Core/LakesideAudioSubsystem.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Player/LakesideCharacter.h"
#include "Renovation/LakesideDirtActor.h"
#include "Renovation/LakesidePlacedFurnitureActor.h"
#include "Renovation/LakesideRenovationSubsystem.h"

ULakesidePlacementComponent::ULakesidePlacementComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = false;
}

void ULakesidePlacementComponent::BeginPlay()
{
	Super::BeginPlay();
	OwnerCharacter = Cast<ALakesideCharacter>(GetOwner());
	RestoreSavedFurniture();
}

void ULakesidePlacementComponent::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	DestroyPreviewActor();
	Super::EndPlay(EndPlayReason);
}

void ULakesidePlacementComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (!bIsActive)
	{
		SetComponentTickEnabled(false);
		return;
	}
	UpdatePreviewTransform();
}

void ULakesidePlacementComponent::SetPlacementActive(bool bActive)
{
	if (bIsActive == bActive)
	{
		return;
	}
	bIsActive = bActive;
	if (bIsActive)
	{
		EnsurePreviewActor();
		RefreshPreviewMesh();
		SetComponentTickEnabled(true);
		UpdatePreviewTransform();
	}
	else
	{
		DestroyPreviewActor();
		SetComponentTickEnabled(false);
	}
}

void ULakesidePlacementComponent::CycleItem(int32 Direction)
{
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (!Sub || Sub->GetFurnitureCatalog().Num() == 0)
	{
		return;
	}
	const int32 Num = Sub->GetFurnitureCatalog().Num();
	SelectedIndex = (SelectedIndex + Direction + Num) % Num;
	if (bIsActive)
	{
		RefreshPreviewMesh();
	}
	Sub->EmitToast(FText::Format(FText::FromString(TEXT("已选 {0}")), Sub->GetFurnitureCatalog()[SelectedIndex].DisplayName), 2.0f);
}

void ULakesidePlacementComponent::RotatePreview(float DeltaYawDegrees)
{
	PreviewYaw = FMath::Fmod(PreviewYaw + DeltaYawDegrees + 360.0f, 360.0f);
}

FText ULakesidePlacementComponent::GetPlacementHint() const
{
	switch (PlacementIssue)
	{
	case EPlacementIssue::NoSurface: return FText::FromString(TEXT("对准附近的地面"));
	case EPlacementIssue::WrongSurface: return FText::FromString(TEXT("这件家具要放在地面上"));
	case EPlacementIssue::Unsupported: return FText::FromString(TEXT("边缘没托住，往里挪一点"));
	case EPlacementIssue::Blocked: return FText::FromString(TEXT("这里有东西挡着，换个位置"));
	case EPlacementIssue::Unaffordable: return FText::FromString(TEXT("余额不足，按 Tab 换一件家具"));
	default: return FText::FromString(TEXT("点击左键购买并摆放"));
	}
}

void ULakesidePlacementComponent::UpdatePlacementFeedback(EPlacementIssue Issue)
{
	if (Issue == EPlacementIssue::None)
	{
		auto* Wallet = GetWorld() ? GetWorld()->GetSubsystem<ULakesideWalletSubsystem>() : nullptr;
		if (!Wallet || !Wallet->CanAfford(GetCurrentItem().Price)) Issue = EPlacementIssue::Unaffordable;
	}
	if (PreviewMID)
	{
		PreviewMID->SetVectorParameterValue(TEXT("Color"), Issue == EPlacementIssue::None
			? FLinearColor(0.18f, 0.82f, 0.42f, 1.0f) : FLinearColor(0.88f, 0.24f, 0.22f, 1.0f));
	}
	if (PlacementIssue != Issue)
	{
		PlacementIssue = Issue;
		if (IsValid(OwnerCharacter))
			OwnerCharacter->OnToolChanged.Broadcast(OwnerCharacter->GetCurrentTool(), OwnerCharacter->GetToolDetailText());
	}
}

FLakesideFurnitureItem ULakesidePlacementComponent::GetCurrentItem() const
{
	UWorld* World = GetWorld();
	ULakesideRenovationSubsystem* Sub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (Sub && Sub->GetFurnitureCatalog().IsValidIndex(SelectedIndex))
	{
		return Sub->GetFurnitureCatalog()[SelectedIndex];
	}
	return FLakesideFurnitureItem();
}

void ULakesidePlacementComponent::EnsurePreviewActor()
{
	if (PreviewActor)
	{
		return;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	PreviewActor = World->SpawnActor<AActor>(AActor::StaticClass(), FVector::ZeroVector, FRotator::ZeroRotator, Params);
	if (!PreviewActor)
	{
		return;
	}

	PreviewMeshComp = NewObject<UStaticMeshComponent>(PreviewActor, TEXT("PlacementPreviewMesh"));
	PreviewActor->SetRootComponent(PreviewMeshComp);
	PreviewMeshComp->SetMobility(EComponentMobility::Movable);
	PreviewMeshComp->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	PreviewMeshComp->SetCastShadow(false);
	// Only the translucent placement ghost needs the conventional mesh path.
	PreviewMeshComp->bDisallowNanite = true;
	PreviewMeshComp->RegisterComponent();

	if (UMaterialInterface* BaseMat = ULakesideRenovationSubsystem::LoadPreviewMaterial())
	{
		PreviewMID = UMaterialInstanceDynamic::Create(BaseMat, PreviewActor);
	}
}

void ULakesidePlacementComponent::DestroyPreviewActor()
{
	if (PreviewActor)
	{
		PreviewActor->Destroy();
		PreviewActor = nullptr;
		PreviewMeshComp = nullptr;
		PreviewMID = nullptr;
	}
}

void ULakesidePlacementComponent::RefreshPreviewMesh()
{
	if (!PreviewMeshComp)
	{
		return;
	}
	const FLakesideFurnitureItem Item = GetCurrentItem();
	UStaticMesh* Mesh = !Item.MeshPath.IsEmpty() ? LoadObject<UStaticMesh>(nullptr, *Item.MeshPath) : nullptr;
	if (!Mesh)
	{
		Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
	if (Mesh)
	{
		PreviewMeshComp->SetStaticMesh(Mesh);
		const FVector UseScale = Mesh->GetName().Contains(TEXT("Cube"))
			? FVector(Item.CollisionExtent.X * 2.0f / 100.0f, Item.CollisionExtent.Y * 2.0f / 100.0f, Item.CollisionExtent.Z * 2.0f / 100.0f)
			: Item.Scale;
		PreviewMeshComp->SetWorldScale3D(UseScale);

		if (PreviewMID)
		{
			for (int32 i = 0; i < PreviewMeshComp->GetNumMaterials(); ++i)
			{
				PreviewMeshComp->SetMaterial(i, PreviewMID);
			}
		}
	}
}

void ULakesidePlacementComponent::UpdatePreviewTransform()
{
	if (!IsValid(OwnerCharacter) || !PreviewActor || !PreviewMeshComp)
	{
		return;
	}
	UCameraComponent* Cam = OwnerCharacter->GetFirstPersonCamera();
	UWorld* World = GetWorld();
	if (!Cam || !World)
	{
		return;
	}

	const FVector Start = Cam->GetComponentLocation();
	const FVector End = Start + Cam->GetForwardVector() * PlacementReach;

	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesidePlacement), false, OwnerCharacter);
	Params.AddIgnoredActor(PreviewActor);
	const bool bHit = World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params);

	if (!bHit || !PreviewMeshComp->GetStaticMesh())
	{
		bHasValidSurface = false;
		bCurrentPlacementValid = false;
		PreviewActor->SetActorHiddenInGame(true);
		UpdatePlacementFeedback(EPlacementIssue::NoSurface);
		return;
	}

	// The catalogue contains floor furniture only. Reject props, seat cushions
	// and narrow ledges even when the initial trace hits an upward normal.
	const AActor* Surface = Hit.GetActor();
	const FString Label = Surface ? Surface->GetActorNameOrLabel() : FString();
	bHasValidSurface = Hit.ImpactNormal.Z > 0.98f && Surface &&
		(Surface->ActorHasTag(TEXT("FurnitureSurface")) || Label == TEXT("Lodge_Floor") ||
		 Label == TEXT("Lodge_Deck_West") || Label == TEXT("Lodge_Deck_South") ||
		 Label == TEXT("M1_IslandTerrain") || Label == TEXT("Shed_Floor") || Label.EndsWith(TEXT("_Rug")));
	FVector Snapped = Hit.ImpactPoint;
	if (GridSnapSize > 1.0f)
	{
		Snapped.X = FMath::GridSnap(Snapped.X, GridSnapSize);
		Snapped.Y = FMath::GridSnap(Snapped.Y, GridSnapSize);
	}
	CurrentPlaceLocation = Snapped;

	const FRotator Rot(0.0f, PreviewYaw, 0.0f);
	float MinZOffset = 0.0f;
	if (UStaticMesh* Mesh = PreviewMeshComp->GetStaticMesh())
	{
		MinZOffset = -Mesh->GetBoundingBox().Min.Z * PreviewMeshComp->GetComponentScale().Z;
	}
	PreviewActor->SetActorHiddenInGame(false);
	PreviewActor->SetActorLocationAndRotation(Snapped + FVector(0.0f, 0.0f, MinZOffset), Rot);

	// Overlap validity check (shrink extent slightly so flush floor resting is allowed)
	bool bBlocked = !bHasValidSurface;
	EPlacementIssue Issue = bBlocked ? EPlacementIssue::WrongSurface : EPlacementIssue::None;
	if (!bBlocked)
	{
		const FBox Local = PreviewMeshComp->GetStaticMesh()->GetBoundingBox();
		const FVector Scale = PreviewMeshComp->GetComponentScale();
		FVector CheckExt = Local.GetExtent() * Scale;
		const FVector CheckCenter = PreviewMeshComp->GetComponentTransform().TransformPosition(Local.GetCenter());
		CheckExt.Z = FMath::Max(0.1, CheckExt.Z - 0.8);
		// Check the snapped footprint, including off-centre pivots and rotated corners.
		for (double X : {-0.93, 0.93})
		{
			for (double Y : {-0.93, 0.93})
			{
				FVector Corner = CheckCenter + Rot.RotateVector(FVector(CheckExt.X*X, CheckExt.Y*Y, 0));
				Corner.Z = Snapped.Z;
				FHitResult Support;
				if (!World->LineTraceSingleByChannel(Support, Corner + FVector(0,0,3), Corner - FVector(0,0,3), ECC_Visibility, Params)
					|| Support.ImpactNormal.Z < 0.85)
				{
					bBlocked = true;
					Issue = EPlacementIssue::Unsupported;
				}
			}
		}
		TArray<FOverlapResult> Overlaps;
		FCollisionObjectQueryParams ObjParams;
		ObjParams.AddObjectTypesToQuery(ECC_WorldStatic);
		ObjParams.AddObjectTypesToQuery(ECC_WorldDynamic);
		ObjParams.AddObjectTypesToQuery(ECC_Pawn);
		FCollisionQueryParams OverParams(SCENE_QUERY_STAT(LakesidePlacementOverlap), false);
		OverParams.AddIgnoredActor(PreviewActor);
		if (World->OverlapMultiByObjectType(Overlaps, CheckCenter, Rot.Quaternion(), ObjParams, FCollisionShape::MakeBox(CheckExt), OverParams))
		{
			for (const FOverlapResult& Res : Overlaps)
			{
				if (AActor* OverActor = Res.GetActor())
				{
					if (OverActor->IsA<ALakesideDirtActor>())
					{
						continue;
					}
					bBlocked = true;
					Issue = EPlacementIssue::Blocked;
					break;
				}
			}
		}
	}

	bCurrentPlacementValid = !bBlocked;
	UpdatePlacementFeedback(Issue);
}

bool ULakesidePlacementComponent::TryPlaceCurrentItem()
{
	if (bIsActive) UpdatePreviewTransform();
	if (!bIsActive || !bCurrentPlacementValid)
	{
		return false;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return false;
	}

	const FLakesideFurnitureItem Item = GetCurrentItem();

	// Charge and record in one transaction: the balance and the furniture
	// records are only committed by a single save, and any failure rolls
	// the whole payload (plus the just spawned actor) back.
	ULakesideWalletSubsystem* Wallet = World->GetSubsystem<ULakesideWalletSubsystem>();
	ULakesideSaveGameSubsystem* SaveSub = World->GetSubsystem<ULakesideSaveGameSubsystem>();
	if (!Wallet || !SaveSub)
	{
		return false;
	}
	if (!Wallet->CanAfford(Item.Price))
	{
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->EmitToast(FText::Format(FText::FromString(TEXT("钱不够，{0} 要 ¥{1}")), Item.DisplayName, FText::AsNumber(Item.Price)), 3.0f);
		}
		return false;
	}
	const FLakesideSaveSnapshot Snapshot = SaveSub->CaptureSaveSnapshot();
	const int32 NewBalance = Snapshot.Balance - Item.Price;

	UStaticMesh* Mesh = !Item.MeshPath.IsEmpty() ? LoadObject<UStaticMesh>(nullptr, *Item.MeshPath) : nullptr;
	if (!Mesh)
	{
		Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	}
	const FVector UseScale = (Mesh && Mesh->GetName().Contains(TEXT("Cube")))
		? FVector(Item.CollisionExtent.X * 2.0f / 100.0f, Item.CollisionExtent.Y * 2.0f / 100.0f, Item.CollisionExtent.Z * 2.0f / 100.0f)
		: Item.Scale;

	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	ALakesidePlacedFurnitureActor* Placed = World->SpawnActor<ALakesidePlacedFurnitureActor>(
		ALakesidePlacedFurnitureActor::StaticClass(),
		CurrentPlaceLocation,
		FRotator(0.0f, PreviewYaw, 0.0f),
		Params);
	if (!Placed)
	{
		return false;
	}
	Placed->InitializeFurniture(Item.Id, Item.DisplayName, Item.Price, Mesh, UseScale, Item.Tint);
	UndoStack.Add(Placed);
	SaveSub->SetBalance(NewBalance, false);
	if (!SaveSub->TrySyncFurnitureRecords(GetPlacedFurnitureRecords()))
	{
		SaveSub->RestoreSaveSnapshot(Snapshot);
		UndoStack.RemoveAll([Placed](const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr)
		{
			return !Ptr.IsValid() || Ptr.Get() == Placed;
		});
		Placed->Destroy();
		UE_LOG(LogLakeside, Warning, TEXT("Placement: purchase save failed, rolled back %s"), *Item.Id.ToString());
		return false;
	}
	Wallet->OnBalanceChanged.Broadcast(NewBalance);

	// Placement sound is gameplay feedback, not tied to toast/particles existing.
	if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
	{
		Audio->PlayFurniturePlace(CurrentPlaceLocation);
	}
	if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
	{
		Sub->SpawnBurstParticles(CurrentPlaceLocation + FVector(0.0f, 0.0f, 8.0f), FVector::UpVector, FLinearColor(0.86f, 0.78f, 0.62f, 1.0f), 6, 125.0f, 2.2f);
		Sub->NotifyFurniturePlaced(GetPlacedCount());
		Sub->EmitToast(FText::Format(FText::FromString(TEXT("已放好{0}，花了 ¥{1}")), Item.DisplayName, FText::AsNumber(Item.Price)), 2.4f);
	}
	return true;
}

bool ULakesidePlacementComponent::UndoLastPlacement()
{
	PruneInvalidPlaced();
	if (UndoStack.Num() == 0)
	{
		return false;
	}
	ALakesidePlacedFurnitureActor* Target = UndoStack.Pop().Get();
	if (!IsValid(Target))
	{
		return false;
	}
	const FText Name = Target->GetDisplayName();
	const int32 Price = Target->GetPaidPrice();

	// Refund and record removal commit together or not at all: on a failed
	// save the actor stays alive and back on the undo stack.
	UWorld* World = GetWorld();
	ULakesideWalletSubsystem* Wallet = World ? World->GetSubsystem<ULakesideWalletSubsystem>() : nullptr;
	ULakesideSaveGameSubsystem* SaveSub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	const FLakesideSaveSnapshot Snapshot = SaveSub ? SaveSub->CaptureSaveSnapshot() : FLakesideSaveSnapshot();
	const int32 RefundBalance = Snapshot.Balance + Price;
	bool bCommitted = false;
	if (SaveSub)
	{
		SaveSub->SetBalance(RefundBalance, false);
		bCommitted = SaveSub->TrySyncFurnitureRecords(GetPlacedFurnitureRecords());
	}
	if (!bCommitted)
	{
		if (SaveSub)
		{
			SaveSub->RestoreSaveSnapshot(Snapshot);
		}
		UndoStack.Add(Target);
		UE_LOG(LogLakeside, Warning, TEXT("Placement: undo save failed, kept furniture"));
		return false;
	}
	Target->Destroy();
	if (Wallet)
	{
		Wallet->OnBalanceChanged.Broadcast(RefundBalance);
	}

	if (World)
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayFurnitureRefund();
		}
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->NotifyFurniturePlaced(GetPlacedCount());
			Sub->NotifyFurnitureRefunded(Name, Price);
		}
	}
	return true;
}

bool ULakesidePlacementComponent::RemoveFurniture(ALakesidePlacedFurnitureActor* Target)
{
	if (!IsValid(Target))
	{
		return false;
	}
	const FText Name = Target->GetDisplayName();
	const int32 Price = Target->GetPaidPrice();
	const TArray<TWeakObjectPtr<ALakesidePlacedFurnitureActor>> SavedUndoStack = UndoStack;
	UndoStack.RemoveAll([Target](const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr)
	{
		return !Ptr.IsValid() || Ptr.Get() == Target;
	});

	// Same single transaction as undo: refund plus record removal commit
	// together, otherwise the furniture and the balance both stay put.
	UWorld* World = GetWorld();
	ULakesideWalletSubsystem* Wallet = World ? World->GetSubsystem<ULakesideWalletSubsystem>() : nullptr;
	ULakesideSaveGameSubsystem* SaveSub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	const FLakesideSaveSnapshot Snapshot = SaveSub ? SaveSub->CaptureSaveSnapshot() : FLakesideSaveSnapshot();
	const int32 RefundBalance = Snapshot.Balance + Price;
	bool bCommitted = false;
	if (SaveSub)
	{
		SaveSub->SetBalance(RefundBalance, false);
		bCommitted = SaveSub->TrySyncFurnitureRecords(GetPlacedFurnitureRecords());
	}
	if (!bCommitted)
	{
		if (SaveSub)
		{
			SaveSub->RestoreSaveSnapshot(Snapshot);
		}
		UndoStack = SavedUndoStack;
		UE_LOG(LogLakeside, Warning, TEXT("Placement: remove save failed, kept furniture"));
		return false;
	}
	Target->Destroy();
	if (Wallet)
	{
		Wallet->OnBalanceChanged.Broadcast(RefundBalance);
	}

	if (World)
	{
		if (ULakesideAudioSubsystem* Audio = World->GetSubsystem<ULakesideAudioSubsystem>())
		{
			Audio->PlayFurnitureRefund();
		}
		if (ULakesideRenovationSubsystem* Sub = World->GetSubsystem<ULakesideRenovationSubsystem>())
		{
			Sub->NotifyFurniturePlaced(GetPlacedCount());
			Sub->NotifyFurnitureRefunded(Name, Price);
		}
	}
	return true;
}

int32 ULakesidePlacementComponent::GetPlacedCount() const
{
	int32 Count = 0;
	for (const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr : UndoStack)
	{
		if (Ptr.IsValid())
		{
			Count++;
		}
	}
	return Count;
}

TArray<FLakesideSavedFurniture> ULakesidePlacementComponent::GetPlacedFurnitureRecords() const
{
	TArray<FLakesideSavedFurniture> Records;
	for (const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr : UndoStack)
	{
		if (ALakesidePlacedFurnitureActor* Actor = Ptr.Get())
		{
			FLakesideSavedFurniture Record;
			Record.Id = Actor->GetFurnitureId();
			Record.PaidPrice = Actor->GetPaidPrice();
			Record.Location = Actor->GetActorLocation();
			Record.Rotation = Actor->GetActorRotation();
			Records.Add(Record);
		}
	}
	return Records;
}

void ULakesidePlacementComponent::SyncFurnitureToSave()
{
	UWorld* World = GetWorld();
	ULakesideSaveGameSubsystem* SaveSub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	if (SaveSub)
	{
		SaveSub->SyncFurnitureRecords(GetPlacedFurnitureRecords());
	}
}

bool ULakesidePlacementComponent::RestoreSavedFurniture()
{
	if (bRestoreAttempted)
	{
		return false;
	}
	bRestoreAttempted = true;

	UWorld* World = GetWorld();
	ULakesideSaveGameSubsystem* SaveSub = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
	ULakesideRenovationSubsystem* RenoSub = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
	if (!SaveSub || !RenoSub || SaveSub->GetFurnitureRecords().Num() == 0)
	{
		return false;
	}

	int32 RefundTotal = 0;
	for (const FLakesideSavedFurniture& Record : SaveSub->GetFurnitureRecords())
	{
		const FLakesideFurnitureItem* Found = nullptr;
		for (const FLakesideFurnitureItem& Item : RenoSub->GetFurnitureCatalog())
		{
			if (Item.Id == Record.Id)
			{
				Found = &Item;
				break;
			}
		}
		if (!Found)
		{
			// Catalog entry was renamed or removed after purchase: refund the
			// exact paid price instead of silently deleting the furniture.
			UE_LOG(LogLakeside, Warning, TEXT("Placement: unknown furniture id %s, refunding ¥%d"), *Record.Id.ToString(), Record.PaidPrice);
			RefundTotal += Record.PaidPrice;
			continue;
		}

		UStaticMesh* Mesh = !Found->MeshPath.IsEmpty() ? LoadObject<UStaticMesh>(nullptr, *Found->MeshPath) : nullptr;
		if (!Mesh)
		{
			Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
		}
		const FVector UseScale = (Mesh && Mesh->GetName().Contains(TEXT("Cube")))
			? FVector(Found->CollisionExtent.X * 2.0f / 100.0f, Found->CollisionExtent.Y * 2.0f / 100.0f, Found->CollisionExtent.Z * 2.0f / 100.0f)
			: Found->Scale;

		FActorSpawnParameters Params;
		Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		ALakesidePlacedFurnitureActor* Placed = World->SpawnActor<ALakesidePlacedFurnitureActor>(
			ALakesidePlacedFurnitureActor::StaticClass(), Record.Location, Record.Rotation, Params);
		if (!Placed)
		{
			continue;
		}
		Placed->InitializeFurniture(Found->Id, Found->DisplayName, Record.PaidPrice, Mesh, UseScale, Found->Tint);
		UndoStack.Add(Placed);
	}

	if (RefundTotal > 0)
	{
		// Single snapshot transaction: refund + record sync in one write, so
		// a failed disk write restores both balance and records (the next
		// load retries the refund instead of paying it twice).
		const FLakesideSaveSnapshot Snapshot = SaveSub->CaptureSaveSnapshot();
		const int32 NewBalance = Snapshot.Balance + RefundTotal;
		SaveSub->SetBalance(NewBalance, false);
		if (!SaveSub->TrySyncFurnitureRecords(GetPlacedFurnitureRecords()))
		{
			SaveSub->RestoreSaveSnapshot(Snapshot);
			UE_LOG(LogLakeside, Warning, TEXT("Placement: refund sync failed, snapshot restored"));
		}
		else if (ULakesideWalletSubsystem* Wallet = World->GetSubsystem<ULakesideWalletSubsystem>())
		{
			Wallet->OnBalanceChanged.Broadcast(NewBalance);
		}
	}
	if (UndoStack.Num() > 0)
	{
		RenoSub->NotifyFurniturePlaced(GetPlacedCount());
	}
	return UndoStack.Num() > 0;
}

void ULakesidePlacementComponent::PruneInvalidPlaced()
{
	UndoStack.RemoveAll([](const TWeakObjectPtr<ALakesidePlacedFurnitureActor>& Ptr)
	{
		return !Ptr.IsValid();
	});
}

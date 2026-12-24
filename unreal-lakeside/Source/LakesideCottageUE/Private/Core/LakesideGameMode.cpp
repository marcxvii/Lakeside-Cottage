#include "Core/LakesideGameMode.h"
#include "Core/LakesideHUD.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Engine/World.h"
#include "GameFramework/Controller.h"
#include "LakesideCottageUE.h"
#include "Player/LakesideCharacter.h"

ALakesideGameMode::ALakesideGameMode()
{
	DefaultPawnClass = ALakesideCharacter::StaticClass();
	HUDClass = ALakesideHUD::StaticClass();
}

void ALakesideGameMode::RestartPlayer(AController* NewPlayer)
{
	Super::RestartPlayer(NewPlayer);
	const auto* Save = GetWorld()->GetSubsystem<ULakesideSaveGameSubsystem>();
	APawn* Pawn = NewPlayer ? NewPlayer->GetPawn() : nullptr;
	if (!Pawn || !Save || !Save->HasLoadedSave()) return;

	// Run after possession and furniture restoration. TeleportTo checks capsule clearance.
	for (const FVector Offset : {FVector(0,0,0), FVector(0,120,0), FVector(0,-120,0), FVector(-140,0,0)})
	{
		if (Pawn->TeleportTo(FVector(-675,-120,124) + Offset, FRotator::ZeroRotator))
		{
			NewPlayer->SetControlRotation(FRotator::ZeroRotator);
			return;
		}
	}
	UE_LOG(LogLakeside, Warning, TEXT("Resume entrance blocked; keeping the normal spawn"));
}

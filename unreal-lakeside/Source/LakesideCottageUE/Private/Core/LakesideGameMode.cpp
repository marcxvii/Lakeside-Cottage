#include "Core/LakesideGameMode.h"
#include "Core/LakesideHUD.h"
#include "Player/LakesideCharacter.h"

ALakesideGameMode::ALakesideGameMode()
{
	DefaultPawnClass = ALakesideCharacter::StaticClass();
	HUDClass = ALakesideHUD::StaticClass();
}

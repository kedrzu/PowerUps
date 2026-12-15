#!/usr/bin/env -S bun --conditions=source

import { execute } from '@nzyme/cli-core/execute.js';
import { initialize } from '@nzyme/cli-core/initialize.js';
import { definePenCommands } from '@nzyme/pen/definePenCommands.js';

initialize();

await execute({
    name: 'powerups',
    commands: [...definePenCommands()],
});

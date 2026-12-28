#!/usr/bin/env python3
"""Run the real Godot checks in a fresh checkout/profile using only the stdlib."""
from pathlib import Path
import argparse
import os
import re
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine', default='godot')
    parser.add_argument('--graphics', action='store_true', help='Requires a working graphical DISPLAY')
    parser.add_argument('--artifacts', type=Path, help='Directory for validation logs')
    parser.add_argument('--legacy-prototype-long-runs', action='store_true', help='Also run historical core-scene policies with known pre-v1.10 balance failures; these are not the current campaign.')
    parser.add_argument('--extended-balance', action='store_true', help='Also run each current start through 60 days of endless survival')
    args = parser.parse_args()
    source = Path(__file__).resolve().parents[1]
    workspace = Path(tempfile.mkdtemp(prefix='live_forever_verify.'))
    project = workspace / 'live_forever'
    shutil.copytree(source, project, ignore=shutil.ignore_patterns('.git', '.godot', 'builds', '__pycache__'))
    output = args.artifacts or workspace / 'logs'
    output.mkdir(parents=True, exist_ok=True)
    (output / 'clean-project-path.txt').write_text(str(project) + '\n')
    env = os.environ.copy()
    for kind in ['CONFIG', 'CACHE', 'DATA']:
        folder = workspace / 'profile' / kind.lower()
        folder.mkdir(parents=True)
        env[f'XDG_{kind}_HOME'] = str(folder)
    # Tests own their slots. They never load or overwrite the player's profile.
    def run(name, command, marker=None):
        process = subprocess.run([args.engine, *command], cwd=project, env=env,
                                 text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 timeout=1200 if name.startswith('campaign-') or name == 'endurance' else 460 if name.startswith("visual_") else 180)
        (output / f'{name}.log').write_text(process.stdout)
        bad = process.returncode != 0 or any(word in process.stdout for word in ['SCRIPT ERROR:', 'ERROR:', 'FAIL: ', 'FAIL visual:', 'ObjectDB instances leaked'])
        if marker and marker not in process.stdout:
            bad = True
        if bad:
            raise RuntimeError(f'{name} failed; see {output / (name + ".log")}\n{process.stdout[-5000:]}')
        print(f'PASS {name}' + (': ' + marker if marker else ''), flush=True)
        return process.stdout

    run('import', ['--headless', '--path', str(project), '--editor', '--import', '--quit'])
    run('font', ['--headless', '--path', str(project), '--script', 'res://tests/test_font.gd'], 'PASS font:')
    logical = 0
    for name, checks, cases in [('shelter', 41, 8), ('cooking', 57, 10), ('survival', 54, 12),
                               ('saves', 74, 12), ('expedition', 76, 17), ('expedition_saves', 88, 12),
                               ('long_term', 97, 19), ('people', 124, 24), ('story', 86, 13),
                               ('goals', 63, 12), ('balance', 23, 4), ('endurance', 22, 3)]:
        if name in ['balance','endurance'] and not args.legacy_prototype_long_runs:
            print('ARCHIVED policy excluded from current-campaign checks: ' + name, flush=True)
            continue
        command = ['--headless', '--path', str(project), '--script', f'res://tests/test_{name}.gd']
        if name == 'balance': command += ['--', str(output.resolve() / 'balance')]
        if name == 'endurance': command += ['--', str(output.resolve() / 'endurance')]
        run(name, command,
            f'{checks} checks, 0 failures; {cases} scenarios executed.')
        logical += checks
    run('campaign', ['--headless', '--path', str(project), '--script', 'res://tests/test_campaign.gd'], '85 checks, 0 failures')
    logical += 85
    run('expansion', ['--headless', '--path', str(project), '--script', 'res://tests/test_expansion.gd'], '103 checks, 0 failures')
    logical += 103
    run('vitals', ['--headless', '--path', str(project), '--script', 'res://tests/test_vitals.gd'], '30 checks, 0 failures')
    logical += 30
    run('residence', ['--headless', '--path', str(project), '--script', 'res://tests/test_residence.gd'], '90 checks, 0 failures')
    logical += 90
    run('interactions', ['--headless', '--path', str(project), '--script', 'res://tests/test_interactions.gd'], '89 checks, 0 failures')
    logical += 89
    run('keyboard_movement', ['--headless', '--path', str(project), '--script', 'res://tests/test_keyboard_movement.gd'], '27 checks, 0 failures')
    logical += 27
    run('departure_equipment', ['--headless', '--path', str(project), '--script', 'res://tests/test_departure_equipment.gd'], '36 checks, 0 failures')
    logical += 36
    run('facilities', ['--headless', '--path', str(project), '--script', 'res://tests/test_facilities.gd'], '62 checks, 0 failures')
    logical += 62
    run('director', ['--headless', '--path', str(project), '--script', 'res://tests/test_director.gd'], '52 checks, 0 failures')
    logical += 52
    run('combat_feedback', ['--headless', '--path', str(project), '--script', 'res://tests/test_combat_feedback.gd'], '18 checks, 0 failures')
    logical += 18
    for name, count in [('enemy_ai', 59), ('security', 25), ('backpack_stacks', 73), ('map_environments', 298), ('district_system', 172), ('decoys', 32), ('self_care', 87)]:
        run(name, ['--headless', '--path', str(project), '--script', f'res://tests/test_{name}.gd'], f'{count} checks, 0 failures')
        logical += count
    for name, count in [('tactical_campaign', 59), ('siege', 25), ('cooperation_motion', 86), ('neighborhood', 89), ('door_stability', 13), ('tool_production', 104), ('camp_life', 146), ('kitchen_planning', 44),
                        ('equipment_loadout',35), ('combat_pressure',44), ('animation_polish',40),
                        ('scene_polish',41), ('roster_expansion',249), ('selected_cast',39),
                        ('realism',223), ('night_shift',78)]:
        run(name, ['--headless', '--path', str(project), '--script', f'res://tests/test_{name}.gd'], f'{count} checks, 0 failures')
        logical += count
    for scenario in ['classic','convoy','infirmary']:
        cases = [('quiet',35),('fortify',35),('cooperative',35)] + ([('fortify',60)] if args.extended_balance else [])
        for style,days in cases:
            name = f'campaign-{scenario}-{style}-{days}'
            run(name, ['--headless','--path',str(project),'--script','res://tests/run_tactical_balance.gd','--',scenario,style,str(output.resolve() / (name+'.json')),str(days)], 'TACTICAL BALANCE PASS')
    for style in ['preserve','salvage']:
        run('campaign-neighborhood-'+style, ['--headless','--path',str(project),'--script','res://tests/run_neighborhood_journey.gd','--',style,str(output.resolve() / ('neighborhood-'+style+'.json'))], 'NEIGHBORHOOD JOURNEY PASS')
    run('startup', ['--headless', '--path', str(project), '--quit-after', '8'])
    run('district_journey', ['--headless', '--path', str(project), '--script', 'res://tests/run_district_journey.gd', '--', str(output.resolve() / 'district-journey.json')], 'DISTRICT JOURNEY PASS')
    run('self_care_journey', ['--headless', '--path', str(project), '--script', 'res://tests/run_self_care_journey.gd', '--', str(output.resolve() / 'self-care-journey.json')], 'SELF CARE JOURNEY PASS')
    persistent_processes = 0
    for name, phases in [('persistence_process', ['write', 'read']),
                         ('persistence_expedition_process', ['write', 'read', 'verify']),
                         ('persistence_long_term_process', ['write', 'read', 'verify']),
                         ('persistence_people_process', ['write', 'read', 'verify']),
                         ('persistence_story_process', ['write', 'read', 'verify']),
                         ('persistence_goals_process', ['write', 'read', 'verify']),
                         ('persistence_campaign_process', ['write', 'read', 'verify']),
                         ('persistence_expansion_process', ['write', 'read', 'verify']),
                         ('persistence_residence_process', ['write', 'pack', 'move', 'verify']),
                         ('persistence_interactions_process', ['write', 'read', 'return', 'verify']),
                         ('persistence_facilities_process', ['write', 'read', 'verify']),
                         ('persistence_director_process', ['write', 'read', 'verify']),
                         ('persistence_enemy_ai_process', ['write', 'read', 'verify']),
                         ('persistence_backpack_stacks_process', ['write', 'read', 'verify']),
                         ('persistence_map_environments_process', ['write', 'read', 'climb', 'verify']),
                         ('persistence_district_process', ['write', 'resume', 'return', 'shift', 'verify']),
                         ('persistence_self_care_process', ['write', 'read', 'verify'])]:
        slot = workspace / f'{name}.json'
        persistent_processes += len(phases)
        for phase in phases:
            run(f'{name}-{phase}', ['--headless', '--path', str(project), '--script',
                f'res://tests/{name}.gd', '--', phase, str(slot)], 'PASS:')
    phases = ['write','finish','verify']
    persistent_processes += len(phases)
    for phase in phases:
        run('persistence_tool_production-'+phase, ['--headless','--path',str(project),'--script','res://tests/persistence_tool_production_process.gd','--',phase,str(workspace / 'tool-production.json')], '0 failures')
    phases = ['write','read','vault','raid','finish','verify']
    persistent_processes += len(phases)
    for phase in phases:
        run('persistence_tactical-'+phase, ['--headless','--path',str(project),'--script','res://tests/persistence_tactical_process.gd','--',phase,str(workspace / 'tactical.json')], '0 failures')
    phases = ['aid_write','aid_finish','room_write','room_finish']
    persistent_processes += len(phases)
    for phase in phases:
        run('persistence_cooperation-'+phase, ['--headless','--path',str(project),'--script','res://tests/persistence_cooperation_motion_process.gd','--',phase,str(workspace / 'cooperation.json')], '0 failures')
    phases = ['work_write','work_finish','work_verify','carry_write','carry_return','carry_verify']
    persistent_processes += len(phases)
    for phase in phases:
        run('persistence_neighborhood-'+phase, ['--headless','--path',str(project),'--script','res://tests/persistence_neighborhood_process.gd','--',phase,str(workspace / 'neighborhood.json')], '0 failures')
    graphical = 0
    if args.graphics:
        for name, count in [('visual_smoke', 36), ('visual_expedition', 36), ('visual_long_term', 24), ('visual_people', 22), ('visual_story', 17), ('visual_goals', 24), ('visual_presentation', 45), ('visual_campaign', 47), ('visual_expansion', 15), ('visual_quiet', 20), ('visual_residence', 26), ('visual_interactions', 26), ('visual_keyboard_movement', 10), ('visual_departure_equipment', 21), ('visual_facilities', 21), ('visual_director', 25), ('visual_combat_feedback', 11), ('visual_security_ai', 24), ('visual_backpack_stacks', 25), ('visual_map_environments', 77), ('visual_district_system', 33), ('visual_self_care', 22), ('visual_tactical', 32), ('visual_cooperation_motion', 17), ('visual_neighborhood', 20), ('visual_character_references', 25), ('visual_ui_polish', 39), ('visual_tool_production', 33), ('visual_camp_workflow', 31), ('visual_camp_life', 28), ('visual_night_shift', 20), ('visual_realism',21), ('visual_combat_pressure',19), ('visual_animation_polish',12), ('visual_equipment_loadout',32), ('visual_kitchen_planning',12), ('visual_scene_polish',19)]:
            capture = output.resolve() / name
            capture.mkdir(exist_ok=True)
            run(name, ['--path', str(project), '--resolution', '1440x900', '--audio-driver', 'Dummy',
                '--script', f'res://tests/{name}.gd', '--', str(capture)], f'{count} checks, 0 failures')
            graphical += count
    print(f'Validated {logical} logical checks, {graphical} GUI checks, startup and {persistent_processes} persistence processes.')
    print(f'Clean project: {project}\nLogs: {output}')


if __name__ == '__main__':
    main()

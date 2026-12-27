% BrainSTEM integration of CellExplorer (ce.brainstem)
%
% Exchanges session metadata with BrainSTEM (https://www.brainstem.org).
% CellExplorer works the same without it: nothing here is called by the loading and
% preprocessing functions. See docs/tutorials/brainstem-tutorial.md.
%
% For your scripts
%
% Synchronize, with a review
%   sync               - Compare a session with BrainSTEM and apply the changes (dry run by default)
%   push               - The same, one way: send the session to BrainSTEM
%   pull               - The same, one way: fill the session from BrainSTEM
%   planSync           - Compare only: the plan that sync prints and applies
%   applyPlan          - Carry out a plan, as it is or after editing its actions
%
% Around processing, without questions
%   loadSession        - Load a session and take what changed only in BrainSTEM
%   update             - Send what was measured and what changed only in the session
%   autoSyncSetting    - Switch these automatic updates off or on for this computer
%
% State and lists
%   linkStatus         - How a session is linked, and what waits for a review
%   catalog            - Probe designs, optic fiber designs, species and strains
%   connect            - Connection to a BrainSTEM server, for the 'api' option
%
% The parts these are built from, also used by the windows (ce.ui.brainstem)
%   autoSync           - The work behind update
%   fillNewSession     - Fill a session that has no file yet from BrainSTEM
%   remoteStatus       - Whether BrainSTEM changed since the last synchronization
%   sessionCandidates  - BrainSTEM sessions a session without a link could be linked to
%   loginStatus        - Whether this computer is set up and signed in, without a request
%   localDocument      - The part of a session struct that is synchronized
%   summarize          - Plan items as text rows
%   requirements       - What a plan still needs, and what it would create
%   textDifference     - Two texts line by line, and their merge
%   sessionUrl         - Address of the linked session in BrainSTEM
%   validateSession    - Whether a session struct can be synchronized and stored
%   readSessionFile, saveSessionFile, verifySessionFile - Session file with a revision guard

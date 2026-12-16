import { HomeSectionType } from 'constants/homeSectionType';

/** The label and server media filter for each Continue row. */
export const resumeSections = {
    [HomeSectionType.Resume]: { label: 'HeaderContinueWatching', mediaType: 'Video' },
    [HomeSectionType.ResumeAudio]: { label: 'HeaderContinueListening', mediaType: 'Audio' },
    [HomeSectionType.ResumeBook]: { label: 'HeaderContinueReading', mediaType: 'Book' }
} as const;

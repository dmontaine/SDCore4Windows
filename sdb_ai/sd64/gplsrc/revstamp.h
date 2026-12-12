/* REVSTAMP.H
 * Revision information
 * Copyright (c) 2007 Ladybridge Systems, All Rights Reserved
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3, or (at your option)
 * any later version.
 * 
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 * 
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software Foundation,
 * Inc., 59 Temple Place - Suite 330, Boston, MA 02111-1307, USA.
 * 
 * START-HISTORY:
 * rev WC2.0-2 11 Dec 26 Windows port - release string WC2.0-2, a Windows-only bug-fix release (owner, 11 Dec; RELEASE_1.1 469).
 *            Segment numerics unchanged.
 * rev WC2.0-1 06 Dec 26 Windows port - release string WC2.0-1 (owner, 6 Dec: "prepare 2.0-1"; Linux LC2.0-1
 *            565915c9).  Segment numerics unchanged.
 * rev WC2.0-0 22 Nov 26 Windows port - release string WC2.0-0 (owner, 22 Nov: "WC2.0-0 for core, WS2.0-0 for
 *            [solo]", shown to the user).  Segment numerics unchanged.
 * rev W2.0-0 10 Nov 26 Windows port - release string W2.0-0 (owner, 10 Nov, relayed by Linux mail T1000: both Windows
 *            products are 2.0-0 from now on, in their own stamp scheme).  Segment numerics unchanged.
 * rev W1.2-0 26 Oct 26 Windows port - release string W1.2-0 (owner's instruction;
 *            the changelog's W1.2-0 section).  Segment numerics unchanged.
 * rev W1.1-3 01 Oct 26 Windows port - release string W1.1-3 (owner's instruction;
 *            the changelog's W1.1-3 section).  Segment numerics unchanged.
 * rev W1.1-0 15 Sep 26 Windows port - release string W1.1-0 (RELEASE_1.1).
 *            Segment numerics MAJOR/MINOR/BUILD left as they were, as W1.0-0
 *            itself shipped them out of step (BUILD 2); they are the segment
 *            identity in sysseg.c, not the release string.
 * rev W1.0-0 18 Aug 26 Windows port - SD release string is W1.0-0
 * rev 1.0-2 see sdsys/changelog
 * rev 1.0-1 Add back PROCREAD PROCWRITE
 * rev 0.9-3 Nov 25 move voc back to dynamic file 
 * rev 0.9-2 Mar 25 add sdpyobj function
 * rev 0.9.1 Mar 25 return to single rev track
 * 31 Dec 23 SD launch - prior history suppressed
 * END-HISTORY
 *
 * START-DESCRIPTION:
 *
 * END-DESCRIPTION
 *
 * START-CODE
 */

/* rev 0.9.1 Mar 25 return to single rev track */
/* N O T E:  Must manually edit REVSTAMP.H in GPL.BP */
/* OR run REVSTAMP in sd to sync this version with   */
/* REVSTAMP.H found in GPL.BP                        */
/* Also edit VOC and NEWVOC record $RELEASE          */
#define MAJOR_REV      1
#define MINOR_REV      0
#define BUILD          2
#define SD_REV_STAMP   "WC2.0-2"

#define SD_COPYRIGHT_YEAR "2007"

/* END-CODE */

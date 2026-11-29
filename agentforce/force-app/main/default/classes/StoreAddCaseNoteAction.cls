/**
 * Agent action mirroring v0's add_case_note tool: adds an internal (unpublished) CaseComment
 * recording what was done and why.
 */
public with sharing class StoreAddCaseNoteAction {

    private static final Integer MAX_NOTE_LENGTH = 4000;

    /**
     * Adds one note per request.
     * @param requests One request per note
     * @return One response per request, in order
     */
    @InvocableMethod(
        label='Add Store Case Note'
        description='Add an internal note to a support case recording what was done and why.'
        category='Case Resolution'
    )
    public static List<Response> execute(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }
        Set<String> caseKeys = new Set<String>();
        for (Request req : requests) {
            if (String.isNotBlank(req.caseId)) {
                caseKeys.add(req.caseId.trim());
            }
        }
        try {
            Map<String, Case> casesByKey = StoreAgentSelector.getCases(caseKeys);
            List<CaseComment> notes = new List<CaseComment>();
            List<Integer> noteIndexes = new List<Integer>();
            for (Request req : requests) {
                String key = req.caseId?.trim();
                Case supportCase = String.isBlank(key) ? null : casesByKey.get(key);
                if (String.isBlank(req.body)) {
                    responses.add(failureResponse('Note body must not be empty.', 'INVALID_INPUT'));
                } else if (supportCase == null) {
                    responses.add(failureResponse('Case ' + key + ' not found.', 'NOT_FOUND'));
                } else {
                    notes.add(new CaseComment(
                        ParentId = supportCase.Id,
                        CommentBody = req.body.trim().left(MAX_NOTE_LENGTH),
                        IsPublished = false
                    ));
                    noteIndexes.add(responses.size());
                    responses.add(null);
                }
            }
            if (!notes.isEmpty()) {
                List<Database.SaveResult> results = Database.insert(notes, false, AccessLevel.USER_MODE);
                for (Integer i = 0; i < results.size(); i++) {
                    Integer slot = noteIndexes[i];
                    responses[slot] = results[i].isSuccess()
                        ? successResponse(JSON.serialize(new Map<String, Object>{
                            'id' => results[i].getId(),
                            'case_id' => requests[slot].caseId.trim(),
                            'body' => notes[i].CommentBody,
                            'created_at' => StoreAgentUtil.toIso(StoreAgentUtil.REFERENCE_DATE)
                        }))
                        : failureResponse(results[i].getErrors()[0].getMessage(), String.valueOf(results[i].getErrors()[0].getStatusCode()));
                }
            }
        } catch (QueryException e) {
            responses.clear();
            for (Request req : requests) {
                responses.add(failureResponse(e.getMessage(), e.getTypeName()));
            }
        }
        return responses;
    }

    /** Input: the case and the note text. */
    public class Request {
        @InvocableVariable(label='Case ID' description='The support case to add the note to, e.g. CASE-0001.' required=true)
        public String caseId;
        @InvocableVariable(label='Body' description='The note: what was done and why.' required=true)
        public String body;
    }

    /** Output: the created note as JSON, or an error. */
    public class Response {
        @InvocableVariable(label='Note JSON' description='The created note as JSON.')
        public String noteJson;
        @InvocableVariable(label='Success' description='True when the note was added.')
        public Boolean isSuccess;
        @InvocableVariable(label='Error Message' description='Why the note was not added, if it was not.')
        public String errorMessage;
        @InvocableVariable(label='Error Type' description='Error category, e.g. NOT_FOUND.')
        public String errorType;
    }

    private static Response successResponse(String noteJson) {
        Response res = new Response();
        res.noteJson = noteJson;
        res.isSuccess = true;
        return res;
    }

    private static Response failureResponse(String message, String type) {
        Response res = new Response();
        res.isSuccess = false;
        res.errorMessage = message;
        res.errorType = type;
        return res;
    }
}
